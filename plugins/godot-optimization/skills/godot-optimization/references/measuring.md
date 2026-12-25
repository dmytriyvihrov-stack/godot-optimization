# Measuring a Godot 4 frame

## The frame meter

`frame_meter.gd` (in `scripts.md`) is a `SceneTree` script: it loads a scene, turns V-Sync off and the frame cap to 0, skips a
warm-up, records every frame, and prints one line plus the five worst frames.

Run it as the project's main loop script, with these settings:

- A fixed step of 60 frames a second, so every run steps the game the same way and two builds see the same frames.
- Windowed, never headless: the headless renderer draws nothing, so drawing costs vanish.
- The dummy audio driver: silent, and audio threads out of the numbers.
- The script's own arguments, as key=value pairs: `scene` (the scene to load), `frames` (how many to record, for example
  900), `warmup` (how many to skip first, for example 120), `log` (a text file to append to) and `label` (a name for the
  build, such as before or after).
- A hard time limit on the run, so a hung one cannot block the next.
- If the game starts from a menu or deals a level from a seed, change `_setup_scene` to start that level directly with a
  fixed seed and a throwaway save.

Read it like this:
- **avg** says how heavy the level is; **p95** and **worst** say how it feels. With V-Sync on, every frame over 16.7 ms
  is shown for two refreshes.
- **draw** (frame_pre_draw to frame_post_draw) is the CPU cost of submitting the picture; **gpu** is the GPU's.
  A high draw with a low gpu means too many commands or draw calls; a high gpu means fill (lights, shadows, overdraw).
- **calls** is draw calls in the frame. Hundreds to low thousands in 2D usually means unbatched polygons or one
  material per unit.

## What can fool the meter

- **Two clock states.** An integrated GPU can run a whole run at half its speed. The same paused frame read 2.9 ms in one
  run and 8.3 in the next. Compare GPU times only inside one run.
- **Old and new inside one run.** Put both ways behind a temporary switch, flip it every second or two, file each frame
  under its side, and run it once more with the sides swapped. The machine's noise falls on both alike.
- **The meter's own cost.** A bot that plays the level is inside the tick you are timing (its path search can be the longest tick of the run). Time it apart and take it off. A stopwatch round a callback costs a few
  microseconds a call, so a script with many instances reads high.
- **The least of three runs, tick by tick**, when a fixed seed plays the same game each time: what lies above the least is
  the machine.
- **ANGLE has no GPU timer**: 0 there means no reading.
- **The editor is not the export.** Reading a texture's image comes from memory in the editor and from the GPU in an
  exported game. Run the benchmark from an exported build too.
- **A warm-up you did not see**: if the title screen prepares effects, a run that skips the title pays for them in play.

## Splitting a frame

1. Commit first. Then add a stopwatch round every `_process`, `_physics_process` and `_draw` you suspect:

```gdscript
static var acc: Dictionary = {}
static func t0() -> int: return Time.get_ticks_usec()
static func t1(name: StringName, from: int) -> void: acc[name] = acc.get(name, 0) + Time.get_ticks_usec() - from
```

   and print `acc` divided by the frame count at the end of the run. Rank, then split the top one further.
2. Switch groups off (`visible = false` for drawing, `process_mode = Node.PROCESS_MODE_DISABLED` for logic) one at a
   time and rerun. Print the node paths you switched off.
3. Load the level twice in one process: if a cost disappears the second time it is a first-time cost (shader compile,
   a bake, a texture upload): warm it during loading instead.
4. Revert the stopwatches when done, and only them: the throwaway edit, not the work under it.

## The pixel proof for a drawing change

A `SceneTree` script that draws the old call and the new one side by side and counts pixels that differ:

```gdscript
extends SceneTree

func _initialize() -> void:
	var a := _view(func(ci: CanvasItem) -> void: ci.draw_circle(Vector2(64, 64), 40, Color(1, 0, 0)))
	var b := _view(func(ci: CanvasItem) -> void: Prim.disc(ci, Vector2(64, 64), 40, Color(1, 0, 0)))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var x: Image = a.get_texture().get_image()
	var y: Image = b.get_texture().get_image()
	var differ := 0
	for j in x.get_height():
		for i in x.get_width():
			var p := x.get_pixel(i, j); var q := y.get_pixel(i, j)
			if maxf(maxf(absf(p.r - q.r), absf(p.g - q.g)), maxf(absf(p.b - q.b), absf(p.a - q.a))) * 255.0 > 2.0:
				differ += 1
	print("SAME disc differ=%d" % differ)
	quit(0 if differ == 0 else 1)

func _view(draw: Callable) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i(128, 128); v.transparent_bg = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var n := Node2D.new(); n.draw.connect(func() -> void: draw.call(n))
	v.add_child(n); root.add_child(v)
	return v
```

Run it windowed, with the dummy audio driver. Test every shape size and colour case the game uses, not one.

## The whole-screen proof

Snap the same frame of the same level and seed from both builds (`get_viewport().get_texture().get_image().save_png()`
after a fixed number of frames at the fixed step), then run `img_diff.gd` (in `scripts.md`) on the two pictures. It takes
the old picture, the new one and, if wanted, a path for a picture of the differences; this one may run headless.

Snap the old build twice and diff those too: whatever differs there (particles, a random flicker) is noise; only
differences outside it count.

## Test the proof itself

- **Always include a pair that must differ**, such as two different levels. One comparison tool read only the alpha
  channel and called any two screenshots the same for almost three weeks. Every proof made with it had to be run again.
- **One seed, one picture**: fix the clock and every random generator for the test. Watch for a flicker seeded by a
  node's instance id, since one extra node anywhere changes it.
- **The kept against the fresh**: pause after a drawn frame, throw away everything kept on a key, draw it all again and
  compare. This finds a key that misses something.

## Proving that the game plays the same

- Print a hash of each room's state (positions, speeds) twice a second, and compare old and new over several seeds. Run the
  old build against itself first: where it differs from itself, it proves nothing.
- For a rewritten function, run the old and the new side by side in the game for a while and compare every answer.
- For a map kept up to date in pieces, compare it with one built whole, each tick.
- Two traps in GDScript: `Array(typed_array)` can be the same list and not a copy, so comparing with it later never
  differs (use `duplicate()`). And on Windows `pow` can differ in its last digit between the main thread and a worker
  thread, so generate both sides of a comparison on the same kind of thread.

## A benchmark log

Pick three to five fixed levels and seeds that stress different things (many units, many lights, a big map). A small
script runs the frame meter on each with its `log` argument pointing at one text file, so every build
appends its lines with a label. Before shipping a change that touches drawing or per-frame code, run old and new
alternated twice and compare. A level that got worse is fixed or explained before the change ships.
