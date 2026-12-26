extends SceneTree
## A frame meter for a game on Godot 4.4 or newer. Runs a scene for a fixed number of frames with V-Sync off and no frame cap, and
## prints the average, p95 and worst frame, how many frames went over 17 / 33 / 50 ms, the physics step, the draw step, GPU
## and render CPU time, draw calls and objects drawn, physics ticks a frame, and the worst frames one by one.
##
## phys is the time from the end of the last draw to `_process`: every tick of the frame, the collision signals before it and
## the window's events. gpu and cpu are the sums over the window and every SubViewport in the tree half way through the
## warm-up. A GPU time belongs to a frame drawn several frames earlier, so it is never printed beside a spike. It reads
## "none" on ANGLE, OpenGL ES and the web, where the engine has no GPU timer and may hand back a random number.
##
## Copy it into your project (for example res://tools/frame_meter.gd) and run it windowed, silent, at a fixed tick:
##   godot --path . --audio-driver Dummy --windowed --fixed-fps 60 --script res://tools/frame_meter.gd -- \
##     scene=res://levels/level_3.tscn frames=900 warmup=120 log=user://bench.txt label=main
##
## `--fixed-fps` gives every frame the same number of physics ticks, however slow it was. In play a slow frame is followed by
## several ticks to catch up (8 at most by default), so run once more without that flag and read `ticks` there.
##
## Adapt `_setup_scene` if your game needs a seed, a save slot or a menu skipped before the level runs.
## If it needs one of your autoloads, never write the autoload's name here, nor a class that uses it: this script is compiled
## before they exist. Wait a frame, so that their `_ready` has run, and ask the tree:
##   await process_frame
##   root.get_node("Game").start_level(3)
## A helper script that names an autoload has to come through load(), not by its class name or preload().
## Use a throwaway save: never point this at the player's own progress. Run old and new builds alternated, at least twice each.

var scene_path: String = ""
var frames: int = 600
var warmup: int = 60
var log_path: String = ""
var label: String = ""

var _n: int = 0
var _last_us: int = 0
var _pre_us: int = 0
var _draw_ms: float = 0.0
var _wall: PackedFloat64Array = PackedFloat64Array()
var _draw: PackedFloat64Array = PackedFloat64Array()
var _gpu: PackedFloat64Array = PackedFloat64Array()
var _cpu: PackedFloat64Array = PackedFloat64Array()
var _calls: PackedFloat64Array = PackedFloat64Array()
var _objs: PackedFloat64Array = PackedFloat64Array()
var _ticks: PackedFloat64Array = PackedFloat64Array()
var _last_tick: int = 0
var _post_us: int = 0
var _phys: PackedFloat64Array = PackedFloat64Array()
var _views: Array[RID] = []
var _gpu_timer: bool = false


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"scene": scene_path = kv[1]
			"frames": frames = kv[1].to_int()
			"warmup": warmup = kv[1].to_int()
			"log": log_path = kv[1]
			"label": label = kv[1]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_gpu_timer = not OS.has_feature("web") and not RenderingServer.get_current_rendering_driver_name() in ["opengl3_angle", "opengl3_es"]
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_us = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void:
		_post_us = Time.get_ticks_usec()
		_draw_ms = (_post_us - _pre_us) / 1000.0)
	_setup_scene()


## Load the level to measure. Replace this with whatever your game needs to start a level on a fixed seed.
func _setup_scene() -> void:
	if scene_path == "":
		push_error("frame_meter: pass scene=res://...tscn")
		quit(2)
		return
	if change_scene_to_file(scene_path) != OK:
		push_error("frame_meter: %s did not load, nothing was measured" % scene_path)
		quit(2)


func _process(_delta: float) -> bool:
	var now: int = Time.get_ticks_usec()
	_n += 1
	# An empty window runs at a perfect speed: never report one. Drop this check if your _setup_scene adds the level by hand.
	if _n == maxi(warmup, 2) + 1 and current_scene == null:
		push_error("frame_meter: no level is running after the warm-up, nothing was measured")
		quit(2)
		return false
	if _n == maxi(warmup / 2, 2):
		_measure_viewports()
	if _last_us > 0 and _n > warmup:
		_wall.append((now - _last_us) / 1000.0)
		_draw.append(_draw_ms)
		_phys.append((now - maxi(_post_us, _last_us)) / 1000.0)
		var gpu: float = 0.0
		var cpu: float = 0.0
		for vp: RID in _views:
			if _gpu_timer:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		_gpu.append(gpu)
		_cpu.append(cpu)
		_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_objs.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		_ticks.append(Engine.get_physics_frames() - _last_tick)
	_last_us = now
	_last_tick = Engine.get_physics_frames()
	if _n >= warmup + frames:
		_report()
		quit(0)
	return false


func _measure_viewports() -> void:
	_views = [root.get_viewport_rid()]
	for v: Node in root.find_children("*", "Viewport", true, false):
		_views.append((v as Viewport).get_viewport_rid())
	for vp: RID in _views:
		RenderingServer.viewport_set_measure_render_time(vp, true)


func _report() -> void:
	var s: PackedFloat64Array = _wall.duplicate()
	s.sort()
	var count: int = s.size()
	if count == 0:
		print("frame_meter: no frames measured")
		return
	var p95: float = s[mini(count - 1, int(count * 0.95))]
	var over: Array[int] = [0, 0, 0]
	for v: float in _wall:
		if v > 17.0: over[0] += 1
		if v > 33.0: over[1] += 1
		if v > 50.0: over[2] += 1
	var line: String = "%s %s  avg %.2f  p95 %.2f  worst %.2f  >17 %d  >33 %d  >50 %d  phys %.2f  draw %.2f  gpu %s  cpu %.2f  calls %.0f  objs %.0f  ticks %.2f max %.0f" % [
		label, scene_path, _avg(_wall), p95, s[count - 1], over[0], over[1], over[2],
		_avg(_phys), _avg(_draw), "%.2f max %.2f" % [_avg(_gpu), _most(_gpu)] if _gpu_timer else "none", _avg(_cpu), _avg(_calls), _avg(_objs), _avg(_ticks), _most(_ticks)]
	if _avg(_calls) == 0.0:
		line += "  NOTHING DRAWN"
	print(line)
	# The worst frames, with what the physics and the draw step did in them.
	var idx: Array[int] = []
	for i: int in count:
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return _wall[a] > _wall[b])
	for k: int in mini(5, count):
		var i: int = idx[k]
		print("  spike frame %d  %.2f ms  phys %.2f  draw %.2f  calls %.0f  ticks %.0f" % [i + warmup, _wall[i], _phys[i], _draw[i], _calls[i], _ticks[i]])
	if log_path != "":
		var f: FileAccess = FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line(Time.get_datetime_string_from_system() + "  " + line)


func _most(a: PackedFloat64Array) -> float:
	var m: float = 0.0
	for v: float in a:
		m = maxf(m, v)
	return m


func _avg(a: PackedFloat64Array) -> float:
	if a.is_empty():
		return 0.0
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / a.size()
