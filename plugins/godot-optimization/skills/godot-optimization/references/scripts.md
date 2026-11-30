# The scripts, as code

The directory ships skills as text only, so the four GDScript files live here as code blocks. Save each block as
the file named in its heading inside your project (for example `res://tools/<name>.gd`). The same files are in the
repository's `godot-scripts/` folder: https://github.com/dmytriyvihrov-stack/godot-optimization/tree/main/godot-scripts

## prim.gd

`Prim`: shapes redrawn every frame as batched four-point primitives.

```gdscript
class_name Prim
extends RefCounted
## Shapes drawn every frame as batched primitives (Godot 4, Compatibility renderer). There every draw_polygon,
## draw_colored_polygon, draw_circle, draw_arc and draw_polyline is a polygon of its own: GPU buffers made the frame it is
## drawn and freed the frame after. Measured on a Vega 11 laptop, 200 such quads a frame cost 29 ms on OpenGL and 40 on
## ANGLE; the same quads as draw_primitive 1.8 and 2.2 ms. The shapes here are the same points cut into triangles and
## quads of at most four points (draw_primitive's limit), matching the engine's pixels.
##
## Every primitive has four points: the GLES3 renderer starts a new batch when the point count changes between two
## primitives (rasterizer_canvas_gles3.cpp), so a triangle is sent as a quad with its last point twice.
##
## Only for what is redrawn every frame. A kept drawing (drawn once, redrawn on change) renders its polygons cheaply after
## the first frame, while primitives are batched again every frame: there use the engine's calls, or TriBatch for many shapes.


## A quad, or a triangle, with a colour at each point: draw_polygon's picture to the pixel (prove it with a two-SubViewport diff, see SKILL.md). Its
## quad is cut 0-1-3, 1-2-3, as draw_polygon cuts it; draw_primitive's own cut (0-2) shades a gradient another way.
static func quad(ci: CanvasItem, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	if pts.size() == 3:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[2], pts[2]]), PackedColorArray([cols[0], cols[1], cols[2], cols[2]]), PackedVector2Array())
		return
	if pts.size() != 4:
		ci.draw_primitive(pts, cols, PackedVector2Array())
		return
	var none: PackedVector2Array = PackedVector2Array()
	ci.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[3], pts[3]]), PackedColorArray([cols[0], cols[1], cols[3], cols[3]]), none)
	ci.draw_primitive(PackedVector2Array([pts[1], pts[2], pts[3], pts[3]]), PackedColorArray([cols[1], cols[2], cols[3], cols[3]]), none)


## A convex polygon in one colour (draw_colored_polygon's), cut into a fan off its first point, two triangles a quad.
static func fan(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var n: int = pts.size()
	if n < 3:
		return
	var c4: PackedColorArray = PackedColorArray([col, col, col, col])
	var i: int = 1
	while i + 2 < n:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[i], pts[i + 1], pts[i + 2]]), c4, PackedVector2Array())
		i += 2
	if i + 1 < n:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[i], pts[i + 1], pts[i + 1]]), c4, PackedVector2Array())


## Any simple polygon in one colour (draw_colored_polygon's, convex or not): triangulated as the engine triangulates it
## (Geometry2D.triangulate_polygon), a primitive a triangle. One the engine cannot triangulate draws nothing here either.
## With `cols`, a colour a point (draw_polygon's), shaded across each triangle as the engine's are.
static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, cols: PackedColorArray = PackedColorArray()) -> void:
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	var c4: PackedColorArray = PackedColorArray([col, col, col, col])
	var none: PackedVector2Array = PackedVector2Array()
	var each: bool = cols.size() == pts.size()
	for k: int in range(0, idx.size(), 3):
		if each:
			c4 = PackedColorArray([cols[idx[k]], cols[idx[k + 1]], cols[idx[k + 2]], cols[idx[k + 2]]])
		ci.draw_primitive(PackedVector2Array([pts[idx[k]], pts[idx[k + 1]], pts[idx[k + 2]], pts[idx[k + 2]]]), c4, none)


## A filled circle (draw_circle's): the engine's 64 sides, pixel for pixel.
static func disc(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	if r <= 0.0 or col.a <= 0.0:
		return
	if _unit.is_empty():
		_unit.resize(64)
		for k: int in 64:
			_unit[k] = Vector2(cos(TAU * k / 64.0), sin(TAU * k / 64.0))
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(64)
	for k: int in 64:
		pts[k] = at + _unit[k] * r
	fan(ci, pts, col)


static var _unit: PackedVector2Array = PackedVector2Array()


## draw_arc's line, its points as draw_arc lays them (`points` of them from `a0` to `a1`, the turn clamped to a whole one),
## through `polyline`.
static func arc(ci: CanvasItem, at: Vector2, r: float, a0: float, a1: float, points: int, col: Color, width: float = -1.0) -> void:
	if r <= 0.0 or col.a <= 0.0 or points < 2:
		return
	var d: float = clampf(a1 - a0, -TAU, TAU)
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(points)
	for i: int in points:
		var th: float = (i / (points - 1.0)) * d + a0
		pts[i] = at + Vector2(cos(th), sin(th)) * r
	polyline(ci, pts, col, width)


## draw_polyline's line. Thin (width under 0): a line a piece. Thick: a quad a piece between mitred joints, each point
## pushed out both ways by half the width over the cosine of half its turn, the ends square: the engine's line to the
## pixel, opaque or not (prove it with a two-SubViewport diff, see SKILL.md).
static func polyline(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float = -1.0) -> void:
	var n: int = pts.size()
	if n < 2 or col.a <= 0.0:
		return
	if width < 0.0:
		for i: int in n - 1:
			ci.draw_line(pts[i], pts[i + 1], col, -1.0)
		return
	var cols: PackedColorArray = PackedColorArray([col, col, col, col])
	var none: PackedVector2Array = PackedVector2Array()
	var hw: float = width * 0.5
	var l0: Vector2 = Vector2.ZERO
	var r0: Vector2 = Vector2.ZERO
	for i: int in n:
		var off: Vector2
		if i == 0:
			off = (pts[1] - pts[0]).normalized().orthogonal() * hw
		elif i == n - 1:
			off = (pts[i] - pts[i - 1]).normalized().orthogonal() * hw
		else:
			var na: Vector2 = (pts[i] - pts[i - 1]).normalized().orthogonal()
			var m: Vector2 = (na + (pts[i + 1] - pts[i]).normalized().orthogonal()).normalized()
			off = m * (hw / maxf(0.1, m.dot(na)))
		var l1: Vector2 = pts[i] + off
		var r1: Vector2 = pts[i] - off
		if i > 0:
			ci.draw_primitive(PackedVector2Array([l0, r0, r1, l1]), cols, none)
		l0 = l1
		r0 = r1
```

## tri_batch.gd

`TriBatch`: many shapes of a kept drawing as one mesh.

```gdscript
class_name TriBatch
extends RefCounted
## A kept drawing's shapes as one mesh (Godot 4, Compatibility renderer). Every draw_colored_polygon is a draw call of its
## own, frame after frame, however long the drawing is kept: a level's decor of ~2000 shapes went from 2287 draw calls to
## 112 and from 38 to 19.5 ms a frame. The shapes are triangulated as the engine does (Geometry2D.triangulate_polygon, a
## circle a 64-sided fan off its first point) into one ArrayMesh with a colour per vertex, drawn once with draw_mesh. A
## texture between shapes must flush the run first, so what lies over what never changes.

var ci: CanvasItem
var _v: PackedVector2Array = PackedVector2Array()
var _c: PackedColorArray = PackedColorArray()
var _i: PackedInt32Array = PackedInt32Array()
## The meshes drawn, kept on the CanvasItem (meta `tri_meshes`): its commands hold only their RIDs.
var _kept: Array[ArrayMesh] = []


func _init(on: CanvasItem) -> void:
	ci = on


## draw_colored_polygon's shape. One the engine cannot triangulate (it then draws nothing) is left out here too.
func poly(pts: PackedVector2Array, col: Color) -> void:
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if idx.is_empty():
		return
	var base: int = _v.size()
	_v.append_array(pts)
	for k: int in pts.size():
		_c.append(col)
	for j: int in idx:
		_i.append(base + j)


## draw_rect's filled rect.
func rect(r: Rect2, col: Color) -> void:
	var base: int = _v.size()
	_v.append_array(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
	_c.append_array(PackedColorArray([col, col, col, col]))
	_i.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))


## draw_circle's disc: the engine's 64 sides.
func disc(at: Vector2, r: float, col: Color) -> void:
	if r <= 0.0:
		return
	var base: int = _v.size()
	for k: int in 64:
		_v.append(at + Vector2(cos(TAU * k / 64.0), sin(TAU * k / 64.0)) * r)
		_c.append(col)
	for k: int in range(1, 63):
		_i.append_array(PackedInt32Array([base, base + k, base + k + 1]))


## The shapes so far, drawn now as one mesh.
func flush() -> void:
	if _i.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_INDEX] = _i
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ci.draw_mesh(mesh, null)
	_kept.append(mesh)
	ci.set_meta(&"tri_meshes", _kept)
	_v = PackedVector2Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
```

## frame_meter.gd

A frame meter for any scene.

```gdscript
extends SceneTree
## A frame meter for any Godot 4 game. Runs a scene for a fixed number of frames with V-Sync off and no frame cap, and
## prints the average, p95 and worst frame, how many frames went over 17 / 33 / 50 ms, the draw step, GPU and render CPU
## time, draw calls and objects drawn, and the worst frames one by one.
##
## Copy it into your project (for example res://tools/frame_meter.gd) and run it windowed, silent, at a fixed tick:
##   godot --path . --audio-driver Dummy --windowed --fixed-fps 60 --script res://tools/frame_meter.gd -- \
##     scene=res://levels/level_3.tscn frames=900 warmup=120 log=user://bench.txt label=main
##
## Adapt `_setup_scene` if your game needs a seed, a save slot or a menu skipped before the level runs. Use a throwaway
## save: never point this at the player's own progress. Run old and new builds alternated, at least twice each.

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
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_us = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _draw_ms = (Time.get_ticks_usec() - _pre_us) / 1000.0)
	_setup_scene()


## Load the level to measure. Replace this with whatever your game needs to start a level on a fixed seed.
func _setup_scene() -> void:
	if scene_path == "":
		push_error("frame_meter: pass scene=res://...tscn")
		quit(2)
		return
	change_scene_to_file(scene_path)


func _process(_delta: float) -> bool:
	var now: int = Time.get_ticks_usec()
	_n += 1
	if _last_us > 0 and _n > warmup:
		var vp: RID = root.get_viewport_rid()
		_wall.append((now - _last_us) / 1000.0)
		_draw.append(_draw_ms)
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
		_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_objs.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_last_us = now
	if _n >= warmup + frames:
		_report()
		quit(0)
	return false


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
	var line: String = "%s %s  avg %.2f  p95 %.2f  worst %.2f  >17 %d  >33 %d  >50 %d  draw %.2f  gpu %.2f  cpu %.2f  calls %.0f  objs %.0f" % [
		label, scene_path, _avg(_wall), p95, s[count - 1], over[0], over[1], over[2],
		_avg(_draw), _avg(_gpu), _avg(_cpu), _avg(_calls), _avg(_objs)]
	print(line)
	# The worst frames, with what the draw step and GPU did in them.
	var idx: Array[int] = []
	for i: int in count:
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool: return _wall[a] > _wall[b])
	for k: int in mini(5, count):
		var i: int = idx[k]
		print("  spike frame %d  %.2f ms  draw %.2f  gpu %.2f  calls %.0f" % [i + warmup, _wall[i], _draw[i], _gpu[i], _calls[i]])
	if log_path != "":
		var f: FileAccess = FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line(Time.get_datetime_string_from_system() + "  " + line)


func _avg(a: PackedFloat64Array) -> float:
	if a.is_empty():
		return 0.0
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / a.size()
```

## img_diff.gd

Two screenshots pixel against pixel.

```gdscript
extends SceneTree
## Two pictures pixel against pixel: how many differ by more than 2 of 255 on a channel, and
## the box they lie in; with a third path, the first picture with them painted magenta.
##   godot --headless --script res://img_diff.gd -- a.png b.png [diff.png]

func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var x: Image = Image.load_from_file(a[0])
	var y: Image = Image.load_from_file(a[1])
	var out: Image = x.duplicate() as Image
	var d: int = 0
	var box: Rect2i = Rect2i()
	for j: int in x.get_height():
		for i: int in x.get_width():
			var p: Color = x.get_pixel(i, j)
			var q: Color = y.get_pixel(i, j)
			if maxf(maxf(absf(p.r - q.r), absf(p.g - q.g)), absf(p.b - q.b)) * 255.0 > 2.0:
				d += 1
				out.set_pixel(i, j, Color(1, 0, 1))
				box = Rect2i(i, j, 1, 1) if box.size == Vector2i.ZERO else box.expand(Vector2i(i, j))
	print("DIFF %d px differ  in %s" % [d, str(box)])
	if a.size() > 2:
		out.save_png(a[2])
	quit(0)
```
