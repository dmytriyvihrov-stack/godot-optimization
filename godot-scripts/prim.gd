class_name Prim
extends RefCounted
## Shapes drawn every frame as batched primitives (Godot 4, Compatibility renderer). There every draw_polygon,
## draw_colored_polygon, draw_circle, draw_arc and draw_polyline is a polygon of its own: GPU buffers made the frame it is
## drawn and freed the frame after. Measured on a laptop with an integrated GPU, 200 such quads a frame cost 29 ms on OpenGL and 40 on
## ANGLE; the same quads as draw_primitive 1.8 and 2.2 ms. The shapes here are the same points cut into triangles and
## quads of at most four points (draw_primitive's limit), matching the engine's pixels.
##
## Every primitive has four points: the GLES3 renderer starts a new batch when the point count changes between two
## primitives (rasterizer_canvas_gles3.cpp), so a triangle is sent as a quad with its last point twice.
##
## Only for what is redrawn every frame. A kept drawing (drawn once, redrawn on change) renders its polygons cheaply after
## the first frame, while primitives are batched again every frame: there use the engine's calls, or TriBatch for many shapes.

## The engine's own limit under which a corner counts as flat (CMP_EPSILON, core/math/triangulate.cpp).
const FLAT: float = 0.00001


## A quad, or a triangle, with a colour at each point: draw_polygon's picture to the pixel (prove it with a two-SubViewport
## diff, see SKILL.md). A gradient shows which diagonal the quad was cut along, and draw_polygon's choice depends on which
## way the corners run: 1-3 when every corner turns by a positive cross product, 0-2 when every one is negative. Any other
## quad (not convex, three corners in line, crossed) is cut by the engine itself, through `poly`.
static func quad(ci: CanvasItem, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	if pts.size() == 3:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[2], pts[2]]), PackedColorArray([cols[0], cols[1], cols[2], cols[2]]), PackedVector2Array())
		return
	if pts.size() != 4:
		ci.draw_primitive(pts, cols, PackedVector2Array())
		return
	var a: Vector2 = pts[1] - pts[0]
	var b: Vector2 = pts[2] - pts[1]
	var c: Vector2 = pts[3] - pts[2]
	var d: Vector2 = pts[0] - pts[3]
	var ab: float = a.cross(b)
	var bc: float = b.cross(c)
	var cd: float = c.cross(d)
	var da: float = d.cross(a)
	var none: PackedVector2Array = PackedVector2Array()
	if ab > FLAT and bc > FLAT and cd > FLAT and da > FLAT:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[3], pts[3]]), PackedColorArray([cols[0], cols[1], cols[3], cols[3]]), none)
		ci.draw_primitive(PackedVector2Array([pts[1], pts[2], pts[3], pts[3]]), PackedColorArray([cols[1], cols[2], cols[3], cols[3]]), none)
	elif ab < -FLAT and bc < -FLAT and cd < -FLAT and da < -FLAT:
		ci.draw_primitive(PackedVector2Array([pts[0], pts[1], pts[2], pts[2]]), PackedColorArray([cols[0], cols[1], cols[2], cols[2]]), none)
		ci.draw_primitive(PackedVector2Array([pts[0], pts[2], pts[3], pts[3]]), PackedColorArray([cols[0], cols[2], cols[3], cols[3]]), none)
	else:
		poly(ci, pts, Color.WHITE, cols)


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
## Not a stand-in for a smoothed (antialiased) circle or an outline.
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


## draw_polyline's line. Thin (width under 0): a line a piece. Thick: a quad a piece between the engine's own joints. A joint
## is mitred and never longer than three half-widths; a line whose ends meet is closed with a joint as well; a piece of no
## length takes the direction before it. To the pixel, opaque or not (prove it with a two-SubViewport diff).
static func polyline(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float = -1.0) -> void:
	var n: int = pts.size()
	if n < 2 or col.a <= 0.0:
		return
	if width < 0.0:
		for i: int in n - 1:
			ci.draw_line(pts[i], pts[i + 1], col, -1.0)
		return
	var first: Vector2 = Vector2.ZERO
	var last: Vector2 = Vector2.ZERO
	for i: int in range(1, n):
		var d: Vector2 = (pts[i] - pts[i - 1]).normalized()
		if not d.is_zero_approx():
			if first == Vector2.ZERO:
				first = d
			last = d
	var closed: bool = pts[0].is_equal_approx(pts[n - 1])
	var cols: PackedColorArray = PackedColorArray([col, col, col, col])
	var none: PackedVector2Array = PackedVector2Array()
	var hw: float = width * 0.5
	var before: Vector2 = Vector2.ZERO
	var l0: Vector2 = Vector2.ZERO
	var r0: Vector2 = Vector2.ZERO
	for i: int in n:
		var dir: Vector2 = before
		if i < n - 1:
			var d: Vector2 = (pts[i + 1] - pts[i]).normalized()
			if not d.is_zero_approx():
				dir = d
		if closed and i == 0:
			before = last
		elif closed and i == n - 1:
			before = first
		var off: Vector2
		if not closed and i == 0:
			off = first.orthogonal() * hw
		elif not closed and i == n - 1:
			off = last.orthogonal() * hw
		else:
			off = _joint(dir, before) * hw
		var l1: Vector2 = pts[i] + off
		var r1: Vector2 = pts[i] - off
		if i > 0:
			ci.draw_primitive(PackedVector2Array([r0, r1, l1, l0]), cols, none)   # split across r0 to l1, as the engine does
		l0 = l1
		r0 = r1
		before = dir


## The engine's joint between two directions, in half-widths (compute_polyline_edge_offset_clamped in its canvas culling).
static func _joint(dir: Vector2, before: Vector2) -> Vector2:
	var half: Vector2 = (before * dir.length() - dir * before.length()).normalized()
	var s: float = sin(atan2(half.cross(before), half.dot(before)))
	var length: float = 1.0
	if not is_zero_approx(s) and not dir.is_equal_approx(before):
		length = clampf(1.0 / s, -3.0, 3.0)
	else:
		half = dir.orthogonal()
	if half.is_zero_approx():
		half = dir.orthogonal()
	return half * length
