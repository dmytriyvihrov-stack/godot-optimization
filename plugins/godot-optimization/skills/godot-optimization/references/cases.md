# Cases: symptom, check, fix, proof

Eight costs that are easy to miss, because a profiler or a stopwatch round your own functions does not name most of them. The
numbers were measured on one 2D project (Compatibility renderer, a laptop with an integrated AMD GPU, Godot 4.8, and 4.7 for
case 6). Where an empty test project was used as well, on Godot 4.8, the text says so. Measure before and after on the user's
own game.

In this file: 1 a long frame after tile layers are built, 2 a small change that redraws a big area, 3 the same sheets made at
every load, 4 a game that is slow to close, 5 a cache that goes stale only in exported builds, 6 one physics body with many
shapes, 7 fast shots that ask about everything, 8 a level generator that throws levels away.

## 1. A long frame right after tile layers are built

- **Symptom.** A level builds its `TileSet` or loads it, and the next frame is long although no script runs in it.
- **Why.** With `use_texture_padding` on, which is the default, a `TileSetAtlasSource` draws from a copy of its sheet that
  has a border one pixel wide round each tile, so that neighbours do not bleed in. The engine makes that copy at the end of
  the frame: it reads the sheet back from the graphics card, copies it tile by tile, and uploads it again.
- **Check.** Time the frame after the build. Then switch `use_texture_padding` off on every source for one test run. If that
  frame gets much shorter, this is the cost. In an empty test project, a `TileSet` loaded from disk with six sheets of 576
  small tiles held that frame for 43 to 53 ms, and for 16 to 20 ms with padding off.
- **Fix.** Give the source a sheet that has the border already: set `margins` to 1 by 1, `separation` to 2 by 2, and
  `use_texture_padding` to off before you set the texture. The border repeats the edge pixels of each tile, corners included.
  Every tile must be one cell of the grid: a tile that covers several cells would get gaps inside it. For a sheet that never
  changes, save the bordered picture as a file. For a sheet made by code, make the border from the `Image` you still hold,
  before the upload.
- **What to expect.** On the project, the borders of eight sheets took 101 ms the engine's way and 13.5 ms from the image in
  hand, and the longest frame of a first load fell from between 243 and 273 ms to between 155 and 173. With many tiny tiles a
  GDScript loop can cost as much as it saves. It is still a gain when you choose where the work runs: in a file made ahead,
  between loading steps, or on a worker thread. Only the upload has to stay on the main thread.
- **Proof.** Draw the same layer both ways, at a zoom that is not a whole number, and compare the pixels. It should be zero.
  The engine's copy has no mipmaps, so do not add any to yours.

## 2. A small change that redraws a big area

- **Symptom.** A single slow frame each time a door shuts, a wall breaks or a tile changes. The slow frame grows with the
  size of the drawing and not with the size of the change.
- **Check.** Time the change itself, then the redraw after it. Count how many tiles were worked out again and how many had
  really changed.
- **Fix.** Keep the shapes of each tile, or of each small square, as they came out: its rectangles, or its triangles and
  their colours. On a change, work out only the squares that the change can reach, put them in the place of the old ones, and
  let the redraw join the kept pieces together. Redraw an item only if one of its pieces came out different. Anything placed
  on the changed squares (glows, decorations) follows the same rule.
- **What to expect.** On one kind of level the picture of one change went from 60 to 10 ms, on another from 8.8 to 2.0. The
  average frame did not move. On the first of these, the kept pieces took 15 MB of memory, so leave small drawings as they
  are.
- **Proof.** After each of many random changes, compare the patched pieces with a full rebuild, and also check that every
  item whose pieces changed was redrawn. Test changes in both directions, adding and removing. A patch that looked only at
  the changed squares missed the ones that had just come into view beside them.

## 3. The same sheets made at every load

- **Symptom.** The second visit to a level spends as long on its pictures as the first one.
- **Check.** Load the same level twice in one run and log every picture that code makes, stretches, recolours or gives
  mipmaps to. The ones that appear in both lists are made for nothing the second time.
- **Fix.** Keep each finished sheet in a static dictionary, under a key of everything it was made from. Then make the first
  set while the loading screen waits for something else anyway, such as a generator on a worker thread, one sheet a frame.
- **What to expect.** On the project the sheets of one kind of level took about 140 ms of every visit. Keeping them costs
  about 12 MB of video memory, so give the user both numbers.
- **Proof.** Compare a kept sheet with a fresh one byte for byte, and load the level in every look it can have, to find a key
  that misses something.

## 4. A game that is slow to close

- **Symptom.** The window closes, or stands still, and the process stays for seconds. It is worst for a new player, whose
  game is still making its caches in the background.
- **Check.** Start with an empty user folder, close the window a few seconds after the title appears, and time how long the
  process stays. Repeat after 30 seconds, and from the middle of a level.
- **Why.** Jobs already given to the `WorkerThreadPool` stay in the queue. A node that waits for its own job in `_exit_tree`
  waits for everything queued before it too. In an empty test project with 600 short jobs in the queue, the process ended 6 s
  after the quit when one node waited for a job at the end of the queue. When nothing waited for the jobs, it was still
  running after 24 s and had to be stopped.
- **Fix.** Keep one static flag that says that the game is closing. Set it where the game asks to quit, before anything
  waits. Every queued job reads the flag first and returns at once when it is set. A long job reads it between its steps. Let
  a job that is writing a file finish that file. For the other ways out, add one small node to the root after everything else
  and set the flag in its `_exit_tree`, because the child added last is told first. A scene change adds the new scene after
  it, so then take the node out and add it again, without setting the flag. In a test, `move_child` was not enough. Then wait
  for the jobs you started, as before.
- **What to expect.** On the project a close on an empty profile went from 12 to 18 s down to about 1 s. In the test project
  it took under half a second with the flag.
- **Proof.** Close the game many times from different moments: the exit code is 0 and the log has no errors. Then let the
  game finish its caches and compare them with those of a run that was never cut short.

## 5. A cache that goes stale only in exported builds

- **Symptom.** The game makes sounds, pictures or tables once and keeps them in the user folder. After an update, players
  still get the old ones, and in the editor everything looks right.
- **Why.** Such a cache is often named by the checksum of the files it was made from. An exported build does not hold those
  files under their own names: a script becomes a compiled one, a picture becomes a texture, a text resource becomes a binary
  one. `get_md5` on the old path then gives an empty string, so every version of the game has the same cache name.
- **Check.** Print the checksum in an exported build. Empty means that you have this fault. This was seen for all three kinds
  of file in an empty test project on Godot 4.8 with the default export settings.
- **Fix.** When the checksum is empty, read the small settings file that the export leaves beside the source, with
  `ConfigFile`. It has the source's full name plus `remap` as an extra extension, or `import` for an imported file. The key
  `path` in its section `remap` names the file that the pack really holds (a picture stored in several formats has several
  keys that begin with `path`): take the checksum of that one. Report an error when neither is found, and never use an empty
  name. The game's version number works as a name as well, but then every small update makes all players wait for a new
  cache.
- **Then clear the old ones**, or every update adds another folder. Do it on a worker, only after the new cache is complete.
  Delete only names that your game writes, inside its own cache folder, and leave what a demo or another edition of the game
  in the same user folder still uses.
- **Proof.** Export three builds: the first, one with an unrelated change, and one with a changed source. Play them in turn
  on one throwaway profile. The second must make nothing new, and the third only what changed.

## 6. One physics body with many shapes

- **Symptom.** A map's collision is one static body with hundreds or thousands of shapes, and changing a few of them costs
  milliseconds.
- **Why.** When a shape is taken out, the engine gives every later shape of that body a new number.
- **Check.** Time the removal alone. In an empty test project, taking 8 shapes out of 4000 and putting them back took 1.4 ms;
  switching the same 8 off and on took 0.03.
- **Fix.** Switch a shape off (`disabled`, or `shape_owner_set_disabled`) and leave it on the body. Leave alone every shape
  whose outline came out the same. Inside a physics callback, make the change deferred.
- **What to expect.** On the project one change of about forty shapes went from 9.5 to 0.5 ms. Shapes that are switched off
  stay in memory, so rebuild the body between levels.
- **Proof.** Ask the physics server for the solid points of the map after each change and compare with a body built whole.
  Bodies that touch the map keep their contact now, where they used to lose it for one tick, so a replay may differ in its
  last digits. Tell the user, and have them play it.

## 7. Fast shots that ask about everything

- **Symptom.** The physics tick grows with the number of shots in the air multiplied by the number of things on the level.
- **Check.** Count the questions a tick. A shot that moves in three small steps, and compares itself with every enemy and
  object at each of them, asks three times as much as it needs to.
- **Fix.** Once a tick, make a short list of what lies within reach of the whole tick's path: its length, plus the shot's
  radius, plus the target's own size. The small steps ask only that list, with the same test as before. Take the size from
  the largest shape a target has, or a long object is missed.
- **What to expect.** On the project the ticks with shots in the air went from 4.5 to 3.2 ms on average.
- **Proof.** Run the short list and the full one side by side and compare the first thing each shot meets. Any difference
  means that the reach is too small.

## 8. A level generator that throws levels away

- **Symptom.** Generating a level takes a different time on each seed, now and then about twice as long.
- **Check.** Count the attempts a level over many seeds, and log which rule turned each one down and how late.
- **Fix.** Find the first moment at which that rule's answer is already settled, and ask there. Keep the final check as well.
- **What to expect.** On the project one kind of level took 1.3 attempts on average. The early question took under 1 ms and
  saved about 400 ms of work on each attempt that was turned down.
- **Proof.** Over a few hundred seeds, every level turned down early must be one that the full check turns down too, and the
  levels that come out must be the same as before.
