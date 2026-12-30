---
name: godot-optimization
description: >
  Godot performance optimization: make a Godot 4 game run faster without changing how it looks or plays, and keep it fast.
  Use for low FPS, lag, stutter, freezes and hitches, slow scene or level loads, too many draw calls or nodes, slow
  GDScript, slow shaders and shader stutter, 2D lights, shadows and particles, physics that cannot keep up, profiler
  readings, and a big or slow web export. Also for a speed review of GDScript, scenes, nodes or shaders that run or draw
  every frame, for ANGLE against OpenGL on Windows, V-Sync, benchmarks, and moving from Godot 4.7 to 4.8. The drawing advice
  is for 2D in the Compatibility renderer. Measures first, names the cost, cuts it, and proves that the picture is the same.
  Triggers: godot performance, optimize godot, game optimization, fps drops, frame time, batching, slow gdscript, slow
  shader, slow scene, too many nodes, godot lag, web export too big, лаги, тормозит, оптимизация, производительность, фпс.
---

# Godot 4 optimization: faster, and the same picture

Learned on a real 2D project (Compatibility renderer, a laptop with an integrated AMD GPU, a 2496 x 1664 window), built on
Godot 4.7 and since moved to 4.8 with the techniques inside the game in place (the slim web engine is not
built there yet). The heaviest level went from 38 to 19.5 ms a frame, a level's first load from 4.1 to 2.8 s, and the web
build's load on itch from 21 s to 9 s, with the same picture. Then checked against Godot's engine source and docs and
against how shipped games stayed fast (Halls of Torment, Cassette Beasts, Vampire Survivors, Noita, Factorio).

Files beside this one:
- The Markdown file `techniques` in `references`: **every technique by how much it gave**, with numbers, and what was tried
  and gave nothing. Start there before choosing what to try.
- The Markdown file `recipes` in `references`: how to build the techniques that paid most, step by step, with the details that
  matter.
- The Markdown file `measuring` in `references`: the frame meter, splitting a frame, the proof harness, a benchmark log.
- The Markdown file `web-export` in `references`: a smaller, faster-starting web build (the pack, a slim engine without
  3D, two engine patches, the browser's frame, a first visit).
- The Markdown file `cases` in `references`: eight costs that are easy to miss in a profiler, each as symptom, check, fix and proof:
  tile sheets, small changes that redraw a lot, sheets made twice, slow closing, stale caches, big collision bodies, fast shots,
  level generators.
- The Markdown file `godot-4-8` in `references`: what carries over from 4.7, what to check when moving, what is not
  measured yet.

**The rule above all: a cheaper way must look and play the same.** A cut that changes the picture or the feel (fewer
lights, softer shadows, lower resolution, enemies thinking less often, cheaper collision, fewer effects, a lower physics
tick, a 30 fps mode) is a design change: propose it with numbers, never ship it unasked.

## Three ready scenarios

Pick the one that fits the request. When a job ends, offer the next one in a single sentence.

1. **"Find out why it is slow."** Check the machine, build a frame meter, measure the slow level, split the frame until one
   cost has a name, cut it, prove the picture is the same. Give the result as a table: the cause, what it cost in ms, the fix, the
   number after it, and how it was proven.
2. **"Check this before I commit it."** Go through the changed script, scene or shader for what runs or draws every frame: shape
   calls that do not batch, redraws with nothing changed, allocation in hot paths, scans over every node, a material of its
   own per unit, lights on big items, reads back from the GPU. Give each finding its line, why it costs, and the cheaper way
   that looks the same. Mark what still has to be measured.
3. **"Keep it fast."** Set up a benchmark on three to five fixed levels, write the first numbers down, and run it again
   before each release or after each big change. Then compare with the last entry and name the change that made a level slower.
   Show the history as two charts: the average speed and the longest freeze, version by version.

## What a symptom usually means

A first guess to test by splitting, not an answer:

| Symptom | Look first at |
|---|---|
| Draw calls grow with every unit | a material or texture of its own per unit, or shapes that do not batch |
| GPU time high, draw step low | lights, shadows, a heavy shader, big transparent layers |
| Draw step high, GPU time low | too many draw calls or canvas items, redraws every frame |
| A freeze the first time something appears | a shader, texture or scene used for the first time; in a browser or on ANGLE, suspect `GPUParticles2D` before the rest |
| Every level load has the same freeze | one long step on the main thread, or work done twice |
| A long frame after tile layers are built, with no script in it | the engine giving each tile a border (the `cases` file, 1) |
| One slow frame when a door, a wall or a tile changes | a big area redrawn, or collision rebuilt, for a small change (the `cases` file, 2 and 6) |
| The process stays for seconds after the window is closed | background jobs still in the queue (the `cases` file, 4) |
| Players keep old sounds or pictures after an update | a cache named by files that an export does not hold (the `cases` file, 5) |
| More than one physics tick a frame | a slow frame of any kind: time one tick, and blame physics only if the tick itself is near 16.7 ms |
| Memory or the node count grows with every level | nodes never freed, in the tree or taken out of it: watch the node and orphan node monitors |
| Smooth in the editor, broken or slower exported | a class in a folder the export leaves out, or a read back from the GPU |
| Slow only in the browser | scripts and physics (about 2.5 times slower there), a wait for the GPU, one long background task |

## 1. Before measuring: check the machine

A slow number on a loaded or unplugged laptop sends you hunting a regression that is the machine. Before the first timed
run of a session, and again when a run looks off:

- Is the laptop on its charger, or on battery?
- Is the processor close to idle (under about 15 percent load) before the game starts?
- Which programs use the most processor time right now?
- Which power plan is active?

- On battery, a battery-saver plan, or something heavy running (a browser with many tabs, an AI app, another Godot, a
  video): say so and ask the user to plug in and close what they can. Never kill their programs. If they say go on,
  mark every number as taken under those conditions.
- A laptop drifts 1 to 2 ms a frame as it warms: compare old and new **alternated, at least twice each**, never one run
  against one.
- One Godot run at a time, each with a hard timeout; long batches in the background.
- Test runs silent (Godot's dummy audio driver) and windowed. An unfocused test window is throttled by the OS when V-Sync is
  on: never judge V-Sync from a test window.
- Run on a throwaway save, never the player's own: games that deal content off saved progress lay something else every
  run otherwise, and a probe can corrupt real progress.

## 2. Finding the cost: split until it has a name

Never optimise by guessing. On the project this was learned on, the guesses (shader compiles, physics, one big layer)
were wrong every time; splitting found polygons, draw calls, a view built twice per level, and per-cell loops.

1. **A frame meter** (how to write it: the measuring file): the real game on a fixed level and seed, a fixed step of
   60 frames a second, V-Sync off, the engine's `max_fps` at 0. Per frame: wall time, the physics step, the draw step (the
   rendering server's `frame_pre_draw` to `frame_post_draw`), GPU and render CPU (`viewport_set_measure_render_time`, a few
   frames late), draw calls and items drawn. Report average, p95, worst,
   frames over 17 / 33 / 50 ms, and each spike with what ran in it.
2. **Wrap every `_process`, `_physics_process`, `_draw`, `_integrate_forces`** with a stopwatch (a throwaway edit, on top
   of committed work so a revert cannot lose anything) and rank them per frame. Then wrap the parts inside the top one.
3. **Hide or switch off groups** (`visible = false`, `process_mode = PROCESS_MODE_DISABLED`) and see whether the cost
   moves. Print the path of what you hid: a name can match the wrong node. A cost that stays with everything hidden is
   not the content.
4. **First time, or content?** Load the same level twice in one process. Gone the second time: warm it during loading.
   Still there: it is what is drawn or run.
5. **A micro-benchmark settles an engine question** in a minute (200 `draw_polygon` against 200 `draw_primitive` a frame).

## 3. Drawing in the Compatibility renderer (GLES3, also WebGL 2)

- **Only rects, nine-patches and primitives batch.** `draw_polygon`, `draw_colored_polygon`, `draw_circle`, `draw_arc`,
  `draw_polyline` and `draw_multiline` each make their own GPU buffers when recorded and are a draw call of their own
  every frame after. 200 a frame cost 29 ms on OpenGL (40 on ANGLE), with frames stalled 50 to 250 ms.
- **Redrawn every frame: draw shapes as `draw_primitive`s** (the recipes file, 1), all with four points: a batch
  breaks when the point count changes, so a triangle is a quad with its last point twice. The engine's shapes can be matched to
  the pixel: draw_polygon cuts a quad along a diagonal that depends on the way its corners run; draw_circle is a 64-sided
  fan; a thick polyline has mitred joints and square ends; any polygon is `triangulate_polygon` from `Geometry2D`.
- **Kept (drawn once, redrawn on change) with many shapes: one `ArrayMesh`** with vertex colours, one `draw_mesh`
  (the recipes file, 2); flush before any texture draw so the order holds. 2287 draw calls became 112.
- **Kept with a few shapes: the engine's calls are fine.** Primitives are batched again every frame, so primitives on a
  kept drawing cost more than polygons (it made a level 4 ms slower).
- **Batches break** on a change of texture, material, blend mode, filter, clip, lit or unlit, command type, primitive
  point count. Share textures (atlases) and materials; a unique `ShaderMaterial` per unit stops units batching.
- **Redraw only on change.** A `_draw` is recorded once and kept until `queue_redraw()`. Give it a key of what it shows
  (an int or a small array) and queue a redraw only when the key moves. A flame animated at 12 fps redrawn at 60 is
  five times the work for the same picture.
- **Culling is per CanvasItem, by the rect of its commands.** A level-sized custom drawing is never culled and every
  light touches it: cut big drawings into items about a screen across.
- **Cells on the floor** (telegraphs, cones, rings drawn in pixel cells): test only the cells of the shape's bounding
  box, keep the per-cell test exactly as it was, and lay each row's run of one colour as one rect. Parse colours outside
  the loop. A cone that tested 25 000 cells a frame cost 1.4 ms.
- **No GPU readback during play**: calling `get_image` on a texture or on the viewport's texture stalls the pipeline.
  Keep a CPU copy when you make the texture; import a sheet you read pixels from as an Image.
- **Lights are per pixel**: each light, more so a shadowed one with PCF, costs every pixel it touches, and a shadowed
  light redraws every occluder in range four times a frame. Keep `item_cull_mask` and occluder masks tight, use one
  outline a wall mass as the occluder and not one a tile, and cut lit layers into pieces of about 4 tiles.
- **An empty full-screen effect is still drawn**: hide it until it shows something.
- **Bake what does not change** (floors, walls, decals) into textures or tile layers once; animate only what moves.
- **Pre-warm first-time costs** during loading or on the title screen (bake effect frames, load the sheets a level needs).
  Warm a material the way the game will show it: visible and inside the viewport that draws it, both with a light on it and
  without, because those are two separate programs. Warm it with the same kind of drawing too: a rect, a primitive, a polygon
  or mesh, a nine-patch and a `MultiMesh` each compile their own. In a test on one laptop (Godot 4.8, ANGLE), a material
  already drawn unlit still took about 3 s at its first light. Keep the warmed material loaded: the engine deletes a program
  together with the last user of its shader.

## 4. Scripts (GDScript)

- Typed GDScript everywhere; packed arrays over typed arrays over untyped; int enums over strings.
- "Who is near" from a grid or per-room lists, never a scan of every entity; rooms far from the player sleep.
- Cache per physics frame (the engine's `get_physics_frames`), never per wall time.
- No allocation in hot paths: no `str(array)` as a cache key, no colour parsed from text per frame or per cell, no new Arrays or
  Dictionaries per entity per frame, no lambda called per tile; read a string row once and compare `unicode_at` codes.
- Throttle what nobody needs every frame (an interval in data); spread heavy passes over several frames.
- **Look for work done twice before making it faster** (a level view built by two callers cost 0.4 to 1 s a level).
- A rule that puts far enemies to sleep must leave awake those chasing the player.
- Native code (C++ / GDExtension) only for one proven hot spot, as Halls of Torment and Cassette Beasts did.

## 5. Scenes, nodes, shaders, particles

General Godot advice, not measured on the project above: measure each on the user's game.

- **The editor's profiler and monitors** are a quick first look at which functions cost most. The profiler slows the game
  down, so confirm with the frame meter.
- **Nodes**: every node with a `_process` costs a call a frame, even when it has nothing to do. Switch processing off
  (`set_process`) while a node is idle or far away. Hundreds of identical sprites can be one `MultiMeshInstance2D`, or one
  node that draws them all. A `MultiMesh` is drawn whole or not at all: with 32 of 20 000 on screen, all 20 000 were
  drawn, so make one for each part of the map.
- **Interface**: set a label's text only when it changes. A container lays out its children again when one changes size.
- **Shaders**: the cost is the pixels covered times the work a pixel, so a full-screen effect with many texture samples is the
  first suspect. Switch the material off on a paused frame and read the difference. Anything that does not change from pixel to
  pixel belongs in the vertex function or in a uniform. A shader that reads the screen makes the renderer copy it first.
- **Particles**: a visibility rect much bigger than the effect keeps it from being culled. Let a finished one-shot effect stop
  or free itself. Fewer particles is a change of the look: propose it.
- **The first `GPUParticles2D` can freeze the game** while its shader compiles, on ANGLE and in browsers on Windows (an open
  engine issue). In an empty test project on Godot 4.8 and one laptop: 5 to 8 s on ANGLE and 12 s in a browser. With
  turbulence two of three runs on ANGLE took 58 and 89 s. `CPUParticles2D` showed no such freeze. For a web or ANGLE build,
  offer to convert the effects to `CPUParticles2D`, and compare the look first, because turbulence is lost.

## 6. Physics, loading, pacing

- Keep the project's own physics tick and its interpolation setting; never lower the tick for speed. Interpolation smooths
  movement on screens faster than the tick, but shows a body up to one tick late, which can be felt in a game of quick
  reactions. Where it is off, offer it and name that price. With it on, after a teleport or spawn call
  `reset_physics_interpolation()`. Simple shapes, tight layers and masks, sleeping bodies. `TileMapLayer` (4.5+) merges cell
  shapes per physics quadrant.
- Loading holds the main thread, and a loading animation freezes for every second of it. Time each step of a level's
  load; what comes in bursts (a wave, bullets) is made ahead and pooled; the threaded requests of `ResourceLoader` for big
  resources (not on a single-threaded web build). Give frames back between steps, show a new level's parts a few at a time,
  and load behind the loading screen the pictures a fight will ask for (the recipes file, 6 to 9).
- More than one physics tick a frame in the log can come from slow drawing as well as from a slow tick: time one tick before
  blaming physics.
- **V-Sync** (`window_set_vsync_mode`; Compatibility has only enabled or disabled): with it on, a frame
  that misses one refresh (16.7 ms at 60 Hz) waits for the next and shows at 33 ms. A game averaging 12 ms with a p95 of
  20 reads as 30 to 40 fps. To hold 60, the **p95 and the hitches** must fall under 16.7 ms, not the average. Off, cap
  `max_fps` at the refresh rate.
- On Windows, compare the ANGLE rendering driver (OpenGL over D3D11) with native OpenGL, several runs each. On the laptop
  above native OpenGL swung between 12 and 20 ms on the same build and ANGLE held 13.5 to 15. **First size the canvas item
  buffer** (the `techniques` file, 2): too big a buffer cost ANGLE 7 ms a frame. Offer the switch with numbers, do not make
  it unasked.

## 7. Proving it looks the same (never skip)

- **Shape against shape**: draw the engine's call and the cheap version into two SubViewports (a windowed run: the
  headless mode's dummy renderer draws nothing), read both back, count pixels that differ by more than 2/255. Zero, or it does
  not ship. The harness is in the measuring file.
- **The whole screen**: snap the same frame of the same level and seed from the old build and the new one and diff them
  (the measuring file). Diff the old build against itself too: animated parts differ run to run, and only
  differences outside that area count.
- **Logic**: the same outputs over many cases (a byte-for-byte comparison, many seeds).
- **Test the proof**: give the comparison a pair that must differ. A tool once called every two screenshots the same for weeks.
- The proof catches real bugs: a row-run rewrite once used -1 as "no run" and lost every run at negative cell indices.

## 8. Keeping it fast

- Write a short performance guideline into the repo and point at it from the project's own contributor notes:
  new code that draws, runs every frame or runs while loading follows it.
- A benchmark script on fixed levels and seeds at the target resolution, each run capped, on a throwaway save, appending
  one line a level (avg, p95, worst, frames over 17 / 33, GPU, draw calls) to a text log. Not a csv file inside the Godot
  project: Godot imports it as a translation. Every change that touches drawing or per-frame code adds its lines.
- From three measured versions on, draw the log as two charts, never as one: the average speed, and the longest single frame.
  They move apart: a level can keep its average and lose its freezes, or gain speed and still stop dead once a minute. How to
  draw them honestly is in the measuring file.
- Ship each cut with before and after numbers in the changelog, and the machine's conditions beside them.

## Done when

The machine was checked before the first timed number; the cost was named by splitting, not guessed; each cut is proven
the same (picture and logic); old and new were compared alternated at least twice; the numbers and their conditions
are written down.

## Sources

- Godot's engine source: the GLES3 canvas renderer, the canvas culling code and the GLES3 shader code.
- Godot's documentation: performance (CPU, GPU, general, servers), 2D lights and shadows, jitter and stutter, physics
  interpolation, exporting for the web; the class pages of `CanvasItem`, `Texture2D` and `TileMapLayer`.
- Godot's articles on why the engine is not ECS-based and on Cassette Beasts, and its public benchmarks.
- Interviews and articles on Halls of Torment and Noita; Factorio Friday Facts 204.
