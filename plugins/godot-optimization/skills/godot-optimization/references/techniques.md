# Techniques, by how much they gave

Measured on a real 2D project (Compatibility renderer, a laptop with an integrated AMD GPU, a 2496 x 1664 window), found on
Godot 4.7. Those inside the game are carried over to 4.8; the web engine patches are not built there yet.
Your numbers will differ: use the order to decide what to look at first, then measure.
The rows that point to the cases file were found later. Every cut in the table kept the picture the same, and the play too, but
for the one small difference that case 6 names.

| Technique | Before | After | Section |
|---|---|---|---|
| Shapes drawn as batches instead of one by one | 38 ms a frame, 2287 draw calls | 19.5 ms, 112 calls | 1 |
| A canvas item buffer sized to the game, on ANGLE | 22 to 25 ms a frame | 15 to 17 ms | 2 |
| Lights and shadows together (section 3) | 45 to 55 ms a frame on a dark level | 28 to 35 ms | 3 |
| Shadow casters as outlines, not one a tile | 54 ms of GPU on a paused dark level | 33 ms | 3 |
| Lit layers cut into pieces of about 4 tiles | 20.0 ms of GPU on a paused frame | 16.2 ms | 3 |
| Nothing loaded or built twice in a level load | 4.1 s | 2.8 s | 4 |
| Tile sheets given their border from the image in hand | longest loading frame 243 to 273 ms | 155 to 173 ms | the cases file, 1 |
| A level's first draw shown in parts | worst loading frame 316 ms | 169 ms | 4 |
| Long loading steps split or made cheaper | 42 frames over 150 ms | 7 | 4 |
| Late pictures loaded behind the loading screen | worst frame in play 59 to 70 ms | 41 to 45 ms | 5 |
| Patching a changed area instead of rebuilding it | 1.0 to 1.3 s | 0.03 to 0.09 s | 4 |
| A change of two tiles redrawn from kept pieces | 60 ms | 10 ms | the cases file, 2 |
| Shapes of a big body switched off, not taken out, and unchanged ones left alone | 9.5 ms a change | 0.5 ms | the cases file, 6 |
| Background jobs told that the game is closing | 12 to 18 s to close on a new profile | about 1 s | the cases file, 4 |
| The start of a browser build, two engine patches | main thread held 18 to 27 s | 11 to 14 s | the web export file |
| A web frame without a wait for the GPU | 9 to 12 ms busy on the title | 5 to 6 ms | the web export file |

In this file: 1 drawing, 2 ANGLE and native OpenGL, 3 lights, shadows and tile layers, 4 loading a level, 5 single slow frames in
play, 6 scripts and physics, 7 what gave nothing.

## 1. Drawing: fewer, fuller batches

- Shapes redrawn every frame as four-point primitives; many kept shapes as one mesh (recipes 1 and 2).
- **A single atlas for many small pictures drawn together.** Animated effects that each had a texture of their own were a
  draw call each: 337 calls to 109, and the busiest frames 29 to between 18 and 20.5 ms.
- **Find what splits a batch.** Freeze a frame, hide each visible canvas item alone and read the draw calls. An item that
  takes more than one call off is splitting its neighbours' batch: usually an untextured rect between two textured ones,
  or icon, caption, icon, caption. Draw all the backs, then all the icons, then all the captions.
- **Never chase calls that are already few.** Below about 100 calls, taking 10 off gave nothing that could be measured.
- **Redraw on a key.** Interface panels and animated props redrew every frame with nothing changed: 16.5 redraws a
  frame came down to 9.4. Then check the key itself: one that spared a redraw in four and was built every frame
  was not worth keeping.
- **An empty full-screen effect still costs its pixels.** A damage overlay drawn with nothing on it took 1.3 ms of GPU.
  Hide it until it shows something. Alpha 0 in the colour is still drawn; alpha 0 in `modulate`, or `visible` off, is not.

## 2. ANGLE and native OpenGL on Windows

- **The canvas item buffer.** Project setting `item_buffer_size`, in the GL Compatibility part of Rendering (16384 by
  default). On ANGLE, every flush (each canvas layer, light pass, clip or screen copy) cost time in proportion to the
  capacity of the buffer, not to what was drawn. 60 canvas layers of 4 sprites each: 25 ms a frame at 16384, 17 at 8192,
  6 at 128.
- **Native OpenGL is the other way round**: it slows when one frame needs several buffers, so size the buffer to hold the
  busiest frame, and no more. Log the items drawn a frame on the heaviest levels, take the maximum, go up to the next
  power of two. A value for Windows alone is a feature override of the same setting for Windows.
- **Two speeds.** On this laptop native OpenGL ran the same build at 12 or at 20 ms a frame, whole runs at a time. ANGLE
  gave 13.5 to 15 every time, so it became the default there, with the fallback to native OpenGL left on. This is one
  machine: compare both on yours, several runs each, and look at the spread as well as the average.
- **ANGLE has no GPU timer**: the measured GPU time reads 0 or a meaningless number. Split GPU cost on native OpenGL, or by
  the wall time of a paused frame, compared inside one run.
- **Some players are on ANGLE even if you chose native OpenGL.** On Windows, with the fallback to ANGLE left on, the engine
  switches to it by itself on the devices in `force_angle_on_devices`: many older Intel HD and Iris chips and Radeon R5, R7
  and R9 cards. These are often the weakest machines, so test ANGLE even if the game ships on native OpenGL.
- **Test the first start as well.** Godot keeps compiled shaders on disk, so the developer's machine hides a wait that a new
  player gets. One particle effect on ANGLE froze the game for 5.6 s on the first start and took 0.03 s on the second. Empty
  the `shader_cache` folder in the game's user data, use the weakest Windows laptop you can find, and time ANGLE and native
  OpenGL. The graphics driver may keep a cache of its own, so only the first try on a machine is certain to show the full
  wait.

## 3. Lights and shadows, the same look

- **Casters.** An occluder on every wall tile is drawn again for each shadowed light, four times a frame. Trace the
  outline of each wall mass and use that instead.
- **Lit layers in pieces.** A light costs every pixel of every item it touches, and an item keeps only a limited number of
  lights, so a level-sized item can silently lose some. Tile layers with a rendering quadrant of 4 and big custom drawings
  cut into 4-tile pieces took 23 percent of the GPU time off. Pieces of 2 tiles gave no more and cost more CPU.
- **Look at Y-sort before setting the quadrant.** A tile layer with Y-sort on ignores its rendering quadrant and groups its
  tiles by row, so a row is drawn at its full length. On a map 512 tiles wide with 80 on screen, Godot 4.8 drew all 24 576
  tiles, against 4 032 with Y-sort off and a quadrant of 4. If only the props need sorting, keep the floor on a layer without
  it. If the tiles need it, cut the map into several layers side by side: in a test, layers 64 tiles wide drew a quarter as
  many tiles as a single layer.
- **Take out what cannot be seen**: an invisible helper layer over the whole level was being lit by every light.
- **A discard shader on clear pixels pays only under lights.** Without lights it cost more than it saved: wear it only
  while lights stand.
- **Rays**: test the cheap things first (distance, fade, a wall beside the tile). 2.0 to 0.8 ms a frame.
- Fewer lights, hard shadow edges and a lower resolution all save more, and all change the look: offer them with
  numbers.

## 4. Loading a level

- **Look for the same work done twice first.** Nothing kept the `PackedScene` of each prop, so its file was read and
  parsed again for every one placed: about 4 ms each, up to 1.2 s a level. Collision shapes were made for tiles and
  thrown away. The window's buffers were built twice.
- **A single pass over the map into a byte array.** A callable a tile, asking the map up to nine times, took 686 ms; a plain
  method over a grid read once took 99.
- **Give a frame back between steps** so the loading animation moves (recipe 6). Then list the stretches that still
  run longer than a slice, and split or cheapen those.
- **Reveal a new level in parts** (recipe 7). Its first frame otherwise has to prepare every texture and
  record every drawing at once.
- **Use worker threads** for what is only arrays and images. Not on a web build without threads.
- **Patch, do not rebuild.** When one part of a level changes, redo the changed box and what touches it, and compare the
  result with a full rebuild.
- **Make the next level early**, while a results screen is up. Use it only if everything it was made from (the seed, the
  level, the options) is still the same, and make sure that asking early writes nothing to the save. From the press to the
  level: 1.7 to 1.3 s.
- **Pictures bigger than they are ever shown.** An uncompressed picture takes 4 bytes a pixel in video memory, whatever its
  file weighs: 4 MB at 1024 x 1024, 0.25 MB at 256 x 256. List the largest textures, and compare each with its size on screen
  at the highest resolution the game offers. Size Limit in the import settings shrinks one without touching the source file.
  The game then sees the smaller size, so a sprite needs a bigger scale and an atlas new regions. Compare screenshots: the
  picture may change. VRAM compression is no substitute in 2D, because Godot's documentation warns of visible artifacts.
- **Take every threaded load you asked for.** The order is `load_threaded_request`, then `load_threaded_get_status` once a frame,
  then `load_threaded_get` when it says loaded. A request that nobody takes stays in memory: in a test on Godot 4.8 a 40 MB
  resource was still there 60 frames later. A path asked for twice was freed only after it was taken twice. So a level
  that is left while it loads must still take what it asked for, and drop it.

## 5. Single slow frames in play

- **Pictures first needed in the middle of a fight** (a drop, a rare enemy, an effect): list them per level
  and load them one a frame behind the loading screen.
- **GPU memory taken by the renderer itself** (recipe 9). The first thing that reads the screen makes a copy of
  the whole window with its smaller levels (21 MB at 2496 x 1664). Each canvas drawn takes a set of buffers, and the renderer adds
  more sets when the GPU falls behind, 1 to 2 ms each. Cause both behind the loading screen. The largest amount taken in
  one frame of play went from 5.9 to 0.4 MB.
- **First use of a blend mode or material**: draw it once into a tiny viewport on the title screen. A viewport with no light
  in it warms only the unlit program: add a light there for whatever will be lit in play. Each kind of drawing is a program
  too. One small new material on ANGLE cost 60 to 90 ms as a rect, then 55 to 70 more each as a primitive, a polygon and a
  `MultiMesh`, and 90 to 125 as a nine-patch. An atlas rect after a plain one cost almost nothing.
- **The same second in two runs of one seed** means the hitch is real. A hitch that moves is the machine.

## 6. Scripts and physics

- **Parse a colour string once.** A layered sprite parsed its colours from text up to five times a frame: 9.9 to 1.7 ms.
- **Lists by kind**, kept when things are added or removed, instead of walking every prop for the one kind that matters.
- **Ask only when something moved**: which tile a body stands on, whether a level has any hazard of a given kind at all.
- **Set engine properties only on a change**: a collision layer, a sprite's offset or scale.
- **Debug timers off in play**: names built for a profiler nobody was reading cost every enemy every tick.
- **Far areas asleep, with one warning.** A rule by distance or by area can also put enemies to sleep in the
  middle of a chase. Leave awake those that know of the player and are within a set distance, and test the rule with a
  player who only runs.
- **Catch-up ticks.** When one physics tick takes longer than a 60th of a second, the engine runs up to 8 a frame, each as
  slow. Log the ticks a frame and time one tick: a number above 1 also appears when only the drawing is slow.

## 7. Tried, and gave nothing

- One shared material for all enemies: the same number of calls, something else was between them.
- Hiding bodies outside the screen: 0.1 to 0.4 ms at best. The engine already culls them.
- A full-screen overlay drawn in squares with the clear ones left out: the same GPU time, it covered nearly everything.
- Hiding empty canvas layers: nothing.
- Freeing dead and broken objects in areas the player has left: 0.15 ms a tick at best.
- A newer GPU driver: the same.
- A web engine built for speed instead of size: 2 MB more on the wire, the same frame.
- Spreading that sleep and wake over several frames: nothing.
