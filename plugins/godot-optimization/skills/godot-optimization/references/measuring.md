# Measuring a Godot 4 frame

## The frame meter

Write the frame meter as a `SceneTree` script: it loads a scene, turns V-Sync off and the frame cap to 0, skips a
warm-up, records every frame, and prints one line plus the five worst frames.

Run it as the project's main loop script, with these settings:

- A fixed step of 60 frames a second, so every run steps the game the same way and two builds see the same frames.
- Windowed, never headless: the headless renderer draws nothing, so drawing costs vanish.
- The dummy audio driver: silent, and audio threads out of the numbers.
- The script's own arguments: `scene` (the scene to load), `frames` (how many to record, for example
  900), `warmup` (how many to skip first, for example 120), `log` (a text file to append to) and `label` (a name for the
  build, such as before or after).
- A hard time limit on the run, so a hung one cannot block the next.
- If the game starts from a menu or deals a level from a seed, change the script to start that level directly with a
  fixed seed and a throwaway save.

Read it like this:
- **avg** says how heavy the level is; **p95** and **worst** say how it feels. With V-Sync on, every frame over 16.7 ms
  is shown for two refreshes.
- **draw** (frame_pre_draw to frame_post_draw) is the CPU cost of submitting the picture; **gpu** is the GPU's.
  A high draw with a low gpu means too many commands or draw calls; a high gpu means fill (lights, shadows, overdraw).
- **calls** is draw calls in the frame. Hundreds to low thousands in 2D usually means unbatched polygons or one
  material per unit.

## Splitting a frame

1. Commit first. Then add a stopwatch round every `_process`, `_physics_process` and `_draw` you suspect,
   and print the time of each, divided by the frame count, at the end of the run. Rank, then split the top one further.
2. Switch groups off (`visible` for drawing, `process_mode` for logic) one at a
   time and rerun. Print the node paths you switched off.
3. Load the level twice in one process: if a cost disappears the second time it is a first-time cost (shader compile,
   a bake, a texture upload): warm it during loading instead.
4. Revert the stopwatches when done, and only them: the throwaway edit, not the work under it.

## The pixel proof for a drawing change

The pixel proof is a `SceneTree` script that draws the old call and the new one side by side and counts pixels that differ.

Run it windowed, with the dummy audio driver. Test every shape size and colour case the game uses, not one.

## The whole-screen proof

Snap the same frame of the same level and seed from both builds (after a fixed number of frames at the fixed step), then compare the two pictures pixel against pixel. The comparison may run headless.

Snap the old build twice and diff those too: whatever differs there (particles, a random flicker) is noise; only
differences outside it count.

## A benchmark log

Pick three to five fixed levels and seeds that stress different things (many units, many lights, a big map). A small
script runs the frame meter on each with its `log` argument pointing at one text file, so every build
appends its lines with a label. Before shipping a change that touches drawing or per-frame code, run old and new
alternated twice and compare. A level that got worse is fixed or explained before the change ships.
