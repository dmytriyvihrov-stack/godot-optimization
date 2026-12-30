# Optimizing a Godot 4 game by hand, step by step

No Claude needed. This is the same method the skill follows, as a checklist you can work through yourself. The scripts
it mentions are in `godot-scripts/` at the root of this repository; copy them into your project (for
example `res://tools/`).

The one rule: **a faster version must look and play the same.** Fewer lights, lower resolution, a lower physics tick or
a 30 fps mode are design changes, not optimizations.

## Step 1. Check your machine

Laptops lie. Before timing anything:
- Plug in the charger and use a high-performance power plan.
- Close heavy programs (browsers with many tabs, other game engines, video).
- Expect 1 to 2 ms of drift as the laptop warms up, so always compare old and new **alternated, at least twice each**.

## Step 2. Measure a baseline

1. Pick 3 to 5 levels (or scenes) that are heavy in different ways: many units, many lights, a big map.
2. Run the frame meter on each, windowed and silent:

   ```bash
   godot --path . --audio-driver Dummy --windowed --fixed-fps 60 --script res://tools/frame_meter.gd -- \
     scene=res://levels/level_3.tscn frames=900 warmup=120 log=user://bench.txt label=before
   ```

   Then run it once more without `--fixed-fps 60` and read `ticks`, both the average and `max`. The fixed step hides the
   physics ticks that pile up after a slow frame in play: an average above 1 means that frames in play often run
   more than one tick, so they can be far slower than the first run shows.

   On Windows use the Godot program with `_console` in its name. PowerShell does not wait for the other one.

3. Write down **avg**, **p95**, **worst**, **draw calls**. The p95 matters more than the average: with V-Sync on, any
   frame over 16.7 ms is shown twice, so a game averaging 12 ms with a p95 of 20 feels like 30 to 40 fps.

## Step 3. Find what costs the frame

Do not guess. Guesses are usually wrong.

1. **Read the meter's split.** High `draw` with low `gpu`: too many commands or draw calls (go to step 4). High `gpu`:
   fill cost, lights and shadows (step 4, the lights item). High `phys`: physics ticks and collision signals. None of them:
   scripts (step 5). `gpu none` means that the driver has no timer (ANGLE, the web).
2. **Time your scripts.** Commit first. Then put `Time.get_ticks_usec()` stopwatches round each `_process`,
   `_physics_process` and `_draw` you suspect, sum them per frame, and rank. Split the top one further.
3. **Switch things off.** Set `visible = false` on a group of nodes (drawing) or
   `process_mode = Node.PROCESS_MODE_DISABLED` (logic), rerun, and see if the cost moves. One group at a time.
4. **First time or every time?** Load the same level twice in one run. If a hitch disappears the second time, it is a
   first-time cost (shader compile, texture upload): do it during loading instead.

## Step 4. Fix drawing (Compatibility renderer, also the web)

- **Polygons are not batched.** `draw_polygon`, `draw_colored_polygon`, `draw_circle`, `draw_arc`, `draw_polyline`
  each cost a draw call every frame. 200 of them cost 29 ms in our test.
  - Redrawn every frame: use `Prim` (`prim.gd`), which draws the same shapes as batched `draw_primitive` quads.
  - Drawn once and kept, many shapes: use `TriBatch` (`tri_batch.gd`), one mesh and one draw call.
  - Drawn once and kept, a few shapes: leave the engine's calls alone.
- **Redraw only on change.** Don't call `queue_redraw()` every frame. Keep a small key of what the drawing shows and
  redraw only when it changes.
- **Batches break** on a texture, material, blend mode or clip change. Use atlases, and share one material instead of
  one per unit.
- **Cut huge drawings into screen-sized pieces.** Culling works per CanvasItem, so a level-sized `_draw` is never culled.
- **Lights cost per pixel**, shadowed ones much more. Keep cull masks tight, use one outline a wall mass as the occluder
  instead of one a tile, and cut lit layers into pieces of about 4 tiles.
- **On Windows, compare ANGLE with native OpenGL**, several runs each, and size
  `rendering/gl_compatibility/item_buffer_size` to your busiest frame. Too big a buffer cost ANGLE 7 ms a frame in our game.
- **Never read the GPU during play** (`get_texture().get_image()` stalls). Keep a CPU copy instead.
- **Bake what never changes** (floors, walls, decals) into textures or tile layers.

## Step 5. Fix scripts, physics and loading

- Use typed GDScript and packed arrays in hot code. Don't allocate per frame (no new Arrays or Dictionaries per entity,
  no `Color("#hex")` in loops).
- Find "who is near" with a grid or per-room lists, not by looping over every entity.
- Look for work done twice before making it faster.
- Keep the physics tick you have. Physics interpolation makes movement smoother, but shows a body up to one tick late: try it, and
  decide by the feel. Use simple shapes and tight collision layers.
- Do heavy loading during a loading screen; pool things that spawn in bursts (bullets, waves).
- Give frames back between loading steps, and show a new level a few parts at a time.
- Keep the `PackedScene`s you spawn from in memory, or each one is read and parsed again.
- A long frame after tile layers are built is often the engine adding a border to each tile: `TilePad` (`tile_pad.gd`) makes it
  where you choose.
- If the game is slow to close, tell the queued background jobs first (recipe 11 in [RECIPES.md](godot-scripts/RECIPES.md)).
- On a body with many shapes, switch a shape off instead of removing it.
- Eight such cases, each with symptom, check, fix and proof: [cases.md](plugins/godot-optimization/skills/godot-optimization/references/cases.md).
- Every technique with its numbers, and what gave nothing: [techniques.md](plugins/godot-optimization/skills/godot-optimization/references/techniques.md).

## Step 6. Prove nothing changed

- **Screenshots:** snap the same frame of the same level and seed from the old build and the new one, then compare:

  ```bash
  godot --headless --script res://tools/img_diff.gd -- before.png after.png diff.png
  ```

  It ends with exit code 0 when they match, 1 when they differ and 2 when they could not be compared.
  Also compare the old build against itself: anything that differs there (particles, randomness) is noise.
- **Single shapes:** draw the old call and the new one in two SubViewports and count the pixels that differ (see
  [measuring.md](plugins/godot-optimization/skills/godot-optimization/references/measuring.md)). It should be zero.

- **Test the comparison itself** with two pictures that must differ.

## Step 7. Compare and keep it fast

1. Run the frame meter on old and new, alternated, twice each, with labels (`label=before`, `label=after`).
2. If any level got worse, fix it or explain it before shipping.
3. Write the before and after numbers in your changelog.
4. Rerun the benchmark whenever you change drawing or per-frame code.
5. See the history as two charts, the average speed and the longest freeze of every build: `python bench_chart.py bench.txt`
   ([bench_chart.py](godot-scripts/bench_chart.py)). Give each build its own `label=` when you measure.

## Web builds: load faster

- Exclude folders the game never loads (concept art, references, tests) in every export preset's `exclude_filter`.
- Measure the `.pck` by folder; one forgotten file is often a third of it.
- For a 2D game, build a web export template without 3D (`disable_3d=yes`): our engine went from 10.1 to 8.7 MB on the
  wire. Together with a smaller pack, the page loaded in 9 s instead of 21.
- The build profile, two engine patches and a fix for the exported JavaScript are in `engine/`.
- Details: [web-export.md](plugins/godot-optimization/skills/godot-optimization/references/web-export.md).

More depth on every step: `plugins/godot-optimization/skills/godot-optimization/SKILL.md` (it is plain Markdown, readable
without Claude).

## Commands

The skill's own text describes these in words; here they are to copy.

Check the machine on Windows (PowerShell): charger (2 is plugged in, 1 is battery), processor load, the busiest
programs, the power plan.

```powershell
Get-CimInstance Win32_Battery | Select-Object BatteryStatus,EstimatedChargeRemaining
(Get-CimInstance Win32_Processor).LoadPercentage
Get-Process | Sort-Object CPU -Descending | Select-Object -First 10 Name,CPU
powercfg /getactivescheme
```

On macOS: `pmset -g batt` and `top -l 1 -o cpu | head -20`. On Linux: `cat /sys/class/power_supply/*/status` and
`top -bn1 | head`.

Try ANGLE instead of the OpenGL driver on Windows: add `--rendering-driver opengl3_angle`.

### Build the slim web engine

Use Godot's source at your editor's exact tag and the Emscripten version in that tag's `.github/workflows/web_builds.yml`
(`EM_VERSION`: 4.0.11 for 4.7.2, 6.0.12 for 4.8). Keep all of it outside your game's folder; the
commands below expect Godot's source to be cloned inside this repository's folder. The first build takes about
40 minutes.

```bash
git clone --depth 1 -b 4.7.2-stable https://github.com/godotengine/godot.git
cd godot
git apply ../engine/scene_shader_lazy.patch
git apply ../engine/gdscript_lookup.patch    # 4.7.2 only
scons profile=../engine/slim_2d.py platform=web target=template_release threads=yes arch=wasm32
```

The template is `bin/godot.web.template_release.wasm32.zip`: set it as the web preset's custom release template. After each
export, mend the exported JavaScript:

```bash
python ../engine/web_glue.py path/to/export/index.js
```

Add `optimize=speed` to the `scons` line to try a build for speed. A profile alone cannot set it. In our game it was 2 MB
bigger and no faster.

Serve an exported web build with the headers a threaded build needs, from Godot's source folder:

```bash
python platform/web/serve.py -n -p 8060 -r path/to/export
```

## Sources

- Engine: `drivers/gles3/rasterizer_canvas_gles3.cpp`, `servers/rendering/renderer_canvas_cull.cpp`,
  `drivers/gles3/shader_gles3.cpp` in https://github.com/godotengine/godot
- Docs: https://docs.godotengine.org/en/stable/tutorials/performance/
- https://godotengine.org/article/why-isnt-godot-ecs-based-game-engine/ and https://benchmarks.godotengine.org/
- Halls of Torment: https://fullcleared.com/features/inside-halls-of-torment-an-interview-with-chasing-carrots/
- Cassette Beasts: https://godotengine.org/article/godot-showcase-cassette-beasts/
- Noita: https://80.lv/articles/noita-a-game-based-on-falling-sand-simulation/
- Factorio Friday Facts #204
