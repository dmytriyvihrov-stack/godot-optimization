# Measuring a Godot 4 frame

In this file: the frame meter, what can fool it, splitting a frame, the pixel proof for a drawing change, the whole-screen proof,
testing the proof itself, proving that the game plays the same, a benchmark log, two charts from the log.

## The frame meter

Write it as a script that extends `SceneTree`: the script loads a scene, turns V-Sync off, sets the engine's `max_fps` to 0, skips a
warm-up, records every frame, and prints one line plus the five worst frames.

For each frame record:
- the wall time since the last frame, from the engine's microsecond clock;
- the physics step: the time from the rendering server's `frame_post_draw` to the script's `_process`. It takes in every tick
  of the frame and the collision signals, which run before the first tick reaches a script. Godot's own monitor for physics
  time is no use here: it is renewed once a second and keeps the largest value;
- the draw step: the time between the rendering server's `frame_pre_draw` and `frame_post_draw` signals;
- the GPU and render CPU time, summed over the root viewport and every `SubViewport`, after switching on
  `viewport_set_measure_render_time` for each. A GPU time belongs to a frame drawn several frames earlier (six, in a test on
  Godot 4.8), so report its average and its largest value, and never print it beside a slow frame as that frame's cost;
- the draw calls and the items drawn, from the rendering server's `get_rendering_info`;
- the physics ticks since the last frame, from the engine's `get_physics_frames`.

The line it prints: average, p95 and worst of the wall time, the number of frames over 17, 33 and 50 ms, the averages of
the rest, and the most ticks in one frame. Append the same line to a text file.

Start it as the project's main loop script, with these settings:

- A fixed step of 60 frames a second, so every run steps the game the same way and two builds see the same frames.
- Then one more run **without** the fixed step. The fixed step gives every frame the same number of physics ticks, however
  slow it was, so it hides the ticks that pile up in play. In a test where each physics tick took 20 ms, the meter read
  21 ms a frame with the fixed step and 162 without it, at 8 ticks a frame.
- Windowed, never headless: the headless renderer draws nothing, so drawing costs vanish.
- The dummy audio driver: silent, and audio threads out of the numbers.
- The script's own arguments, as key=value pairs: `scene` (the scene to load), `frames` (how many to record, for example
  900), `warmup` (how many to skip first, for example 120), `log` (a text file to append to) and `label` (a name for the
  build, such as before or after).
- A failing exit code and no line in the log when the level did not load. `change_scene_to_file` returns an error instead of
  stopping, and an empty window then measures as a perfect level of about 1 ms.
- A hard time limit on the run, so a hung one cannot block the next.
- If the game starts from a menu or deals a level from a seed, have the script start that level directly with a
  fixed seed and a throwaway save.
- A script run this way is compiled before the project's autoloads exist, so it fails if it names one, or names or preloads
  a class that does. Wait one frame, take the autoload from the root node with `get_node`, and `load` such helper scripts.

Read it like this:
- **avg** says how heavy the level is; **p95** and **worst** say how it feels. With V-Sync on, every frame over 16.7 ms
  is shown for two refreshes.
- **phys** is the whole physics step. High with one tick a frame, the tick is heavy. High with several, the frames were slow and
  physics is catching up.
- **draw** (frame_pre_draw to frame_post_draw) is the CPU cost of submitting the picture; **gpu** is the GPU's.
  A high draw with a low gpu means too many commands or draw calls; a high gpu means fill (lights, shadows, overdraw).
- **calls** is draw calls in the frame. Hundreds to low thousands in 2D usually means unbatched polygons or one
  material per unit.

## What can fool the meter

- **Two clock states.** An integrated GPU can run a whole run at half its speed. The same paused frame read 2.9 ms in one
  run and 8.3 in the next, so compare GPU times only inside one run.
- **Old and new inside one run.** Put both ways behind a temporary switch, flip it every second or two, file each frame
  under its side, and run it once more with the sides swapped. The machine's noise falls on both alike.
- **The meter's own cost.** A bot that plays the level is inside the tick you are timing (its path search can be the longest
  tick of the run). Time it apart and take it off. A stopwatch round a callback costs a few microseconds a call, so a script
  with many instances reads high.
- **The least of three runs, tick by tick**, when a fixed seed plays the same game each time: what lies above the least is
  the machine.
- **ANGLE and the web have no GPU timer.** The reading is 0, or a meaningless number: one test on ANGLE read 399 931 ms.
  Leave the column out there.
- **A fast mouse on Windows before 4.8.** Godot's notes for 4.8 say that moving a mouse of 2000 Hz or more could slow a game
  badly, and that 4.8 mends it. On 4.7, keep the mouse still while measuring, and ask a player with sudden drops which mouse
  they have. Not measured here.
- **The wrong program on Windows.** Use the one with `console` in its name. A script may not wait for the plain one, so
  it reads no exit code and starts the next run too early.
- **The editor is not the export.** Reading a texture's image comes from memory in the editor and from the GPU in an
  exported game, so run the benchmark from an exported build too.
- **A slow load on a busy machine.** Print beside the total the time of one step that did not change, such as a generator with a
  fixed seed. When that step is slower too, the machine was busy and the run does not count.
- **A warm-up you did not see**: if the title screen prepares effects, a run that skips the title pays for them in play.

## Splitting a frame

1. Commit first. Then add a stopwatch round every `_process`, `_physics_process` and `_draw` you suspect: read the
   microsecond clock at the start and at the end, and add the difference to a static dictionary under the function's name.
   When the run ends, print each sum divided by the frame count. Rank them, then split the top one further.
2. Switch groups off (`visible = false` for drawing, `process_mode` set to disabled for logic) one at a
   time and rerun. Print the node paths you switched off.
3. Load the level twice in one process: if a cost disappears the second time it is a first-time cost (shader compile,
   a bake, a texture upload): warm it during loading instead.
4. Revert the stopwatches when done, and only them: the throwaway edit, not the work under it.

## The pixel proof for a drawing change

Write a script that extends `SceneTree` and draws the old call and the new one side by side:

1. Make two `SubViewport`s of the same size, transparent, always updating, each with one `Node2D` in it. Connect one node's
   `draw` signal to the old way of drawing and the other's to the new way.
2. Wait four frames, then for the rendering server's `frame_post_draw`.
3. Get both textures back as images. For each pixel take the biggest difference among red, green, blue and alpha.
4. Count the pixels where it is over 2 out of 255. Print the count, and end with a failing exit code if it is not zero.
5. Print how many pixels the old way drew as well. If it drew none, the test proved nothing.

This test runs windowed, with the dummy audio driver. Test every shape size and colour case the game uses, not one, and every
shape with its corners listed in both directions: the engine cuts a quad differently for each.

## The whole-screen proof

Save a picture of the same frame of the same level and seed from both builds: after a fixed number of frames at the fixed
step, read the root viewport's texture as an image and save it as a PNG. Then compare the two files with a second script that
counts the pixels where red, green, blue or alpha differs by more than 2 out of 255, prints the box they fall in, and saves a
picture of the differences. That script may run headless. Have it end with one exit code for the same, another for different
and a third for a pair it could not compare (a missing file, different sizes), so that a batch of checks cannot pass by
mistake.

Snap the old build twice and diff those too: whatever differs there (particles, a random flicker) is noise; only
differences outside it count.

## Test the proof itself

- **Always include a pair that must differ**, such as two different levels. A comparison tool read only the alpha
  channel and called any two screenshots the same for almost three weeks. Every proof made with it had to be run again.
- **The same seed, the same picture**: fix the clock and every random generator for the test, and watch for a flicker seeded by a
  node's instance id, since one extra node anywhere changes it.
- **The kept against the fresh**: pause after a drawn frame, throw away everything kept on a key, draw it all again and
  compare. This finds a key that misses something.

## Proving that the game plays the same

- Print a hash of each room's state (positions, speeds) twice a second, and compare old and new over several seeds. First run the
  old build against itself: where it differs from itself, it proves nothing.
- For a rewritten function, run the old and the new side by side in the game for a while and compare every answer.
- For a map kept up to date in pieces, compare it with one built whole, each tick.
- Work that finishes on another thread, such as a navigation bake, lands on a tick that the machine picks, so two runs of one
  build drift apart. For the test only, make that work wait for its result.
- Two traps in GDScript: `Array(typed_array)` can be the same list and not a copy, so comparing with it later never
  differs (use `duplicate()`). And on Windows `pow` can differ in its last digit between the main thread and a worker
  thread, so generate both sides of a comparison on the same kind of thread.

## A benchmark log

Pick three to five fixed levels and seeds that stress different things (many units, many lights, a big map). A small
script runs the frame meter on each with its `log` argument pointing at one text file, so every build
appends its lines with a label. Before shipping a change that touches drawing or per-frame code, run old and new
alternated twice and compare. A level that got worse is fixed or explained before the change ships.

## Two charts from the log

An average hides a freeze: 899 frames of 10 ms and one of 400 still average about 10.4 ms, and the player remembers the 400.
So show the history of a level as two charts, one above the other, with the versions in the same order along the bottom:

1. **The average speed**, in frames per second (1000 divided by the average in ms). Higher is better. Mark 60 with a dashed line.
2. **The longest freeze**, the worst frame of the run in ms. Lower is better. Mark 33 ms, two refreshes of a 60 Hz screen.

To keep them honest:

- One level, one seed, one window size and one machine a chart. Levels go on charts of their own.
- A version measured several times is shown by its quietest run, the one with the lowest average, because nothing makes a run
  faster than the build is. Take the longest freeze from that same run, never the best number of each from different runs.
- The longest freeze is a single frame, so it jumps from run to run. Believe a change that holds over several versions, and
  check a sudden one with two more runs.
- Leave out runs on battery or on a busy machine, and leave no version out because it looks bad: a rise says when
  something was added.
- Both axes start at zero. Never put the two on one chart with two scales.
- Write under the chart what changed besides the code: more content on the level, another graphics driver, a new engine version.
