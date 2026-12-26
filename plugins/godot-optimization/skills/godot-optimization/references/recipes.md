# Recipes, in words

Each recipe says what to build and which details matter. Write the GDScript for the user's own project from it: typed, small,
and proven with the comparison in the measuring file. Write a tool once: before writing a frame meter, a picture comparison or a
drawing helper, look for one in the project, and keep a proven one in its tools folder for the next session. Each drawing
recipe was proven pixel-identical to what it replaces.

In this file: 1 shapes redrawn every frame, 2 many kept shapes as one mesh, 3 redraw on change, 4 cells inside a shape, 5
comparing two ways of drawing, 6 a long load in slices, 7 a level's first draw in parts, 8 scenes held, 9 video memory taken
early.

## 1. Shapes redrawn every frame, as four-point primitives

Write static helpers that take a canvas item, the points and the colours, and call `draw_primitive` in place of the engine's
shape calls.

- Give **every** primitive four points, because a batch breaks when the point count changes. A triangle repeats its last
  point.
- **A quad with a colour a point**: two primitives, cut along the same diagonal as `draw_polygon`, because a gradient shows
  the cut. A convex quad with no three corners in line, whose corners run clockwise in the item's own coordinates (y pointing
  down), is cut into 0, 1, 3, 3 and 1, 2, 3, 3. One that runs the other way is cut into 0, 1, 2, 2 and 0, 2, 3, 3. For any
  other quad ask `triangulate_polygon`. Each corner keeps its own colour, and texture coordinates stay an empty array.
- **Any simple polygon in one colour**: ask `Geometry2D` for `triangulate_polygon` and draw one primitive a triangle. When
  the engine cannot triangulate the shape, draw nothing, as the engine does.
- **A disc**: 64 points on the circle starting at angle 0, drawn as a fan off the first point. This matches a plain
  filled `draw_circle`. It does not stand in for a smoothed (antialiased) circle or an outline: leave those calls as they are.
- **An arc**: clamp the span to one full turn either way, spread the asked number of points evenly from the start angle to
  the end angle, both ends included, then draw a polyline through them.
- **A thick polyline**: each segment has a normal. For an inner point add the normals of the two segments and normalise the
  sum: that is the joint's direction. Its length is half the width divided by the cosine of the angle between that
  direction and the previous segment's normal, and the divisor is never less than one third, so a joint reaches at most
  three half-widths.
  A segment's normal is what `orthogonal()` gives for its direction. A point's left corner is the point moved by its offset,
  and its right corner is the point moved by the opposite of that offset. Draw one four-point primitive a segment, with corners in the order right,
  next right, next left, left: that splits it along the same diagonal as the engine.
  - The two ends are pushed out along their own segment's normal. If the first and the last point are approximately equal,
    the line is closed: then both ends are joints between the last segment and the first. An arc of a full turn is such a
    line.
  - When the line turns straight back, the two normals cancel out: use the next segment's normal at half the width.
  - A segment of no length takes the direction of the one before it.
  - When the width is negative, the line is a thin one: use `draw_line` a segment.

## 2. A kept drawing of many shapes, as one mesh

Write a small `RefCounted` class that collects triangles and draws them at once.

- The collector holds packed arrays of vertices, colours and indices. Adding a polygon triangulates it, appends its points and colours,
  and appends its indices raised by the number of vertices already there. A disc is not triangulated: add its 64 points and
  join them as a fan off the first one, as `draw_circle` does.
- Flushing builds one `ArrayMesh` from those arrays (triangles, with the vertex, colour and index slots filled), draws it
  with a single `draw_mesh`, and empties the arrays.
- **Flush before any texture or text is drawn**, so the order on screen stays the same, and once at the end.
- **Keep the mesh alive.** The canvas item holds only its id. The collector keeps its meshes in an array of its own and sets
  that array as the canvas item's metadata, in place of the one from the previous draw. Without it the drawing disappears.
- Make a new collector in each `_draw`: one reused across redraws keeps every mesh it ever drew.
- When moving old helpers over, give them a static "current collector". When one is set, a helper adds to it; when none is set,
  the helper draws directly.

## 3. Redraw on change

- Build a small integer key from everything the drawing shows: the animation frame (time multiplied by the picture's own
  frame rate, plus the item's own phase, rounded down), plus a flag for each state such as broken or lit, each in digits of
  its own.
- Inside `_process`, leave at once when the item is off screen. Otherwise compute the key, and call `queue_redraw` only when it
  differs from the last one.
- The key must cost less than the drawing it saves. Count how many redraws it spares before keeping it.

## 4. Cells inside a shape: box, the same test, runs of a row

For effects drawn in pixel cells, such as a cone or a ring:

- Work out the bounding box first. For a sector that is its origin, both edge directions at the inner and outer radius, and
  every axis direction that falls inside the span. Add one cell of margin.
- Test only the cells in that box, and keep the original test for a cell word for word.
- Along each row, remember where a run of filled cells began, and draw one rect when it ends. Go one cell past the box so
  that the last run closes.
- Keep "inside a run" as a separate boolean. A special value such as -1 is a trap, because cell indices can be negative.

## 5. Two ways of drawing, compared

See "The pixel proof for a drawing change" in the measuring file.

## 6. A long load in slices

- Write a class with static state: a switch, a start time and one method that every loading step calls and awaits.
- With the switch off, the method returns at once, so tools and tests can use the same loading functions as plain code.
- With it on, the method compares the clock with the start time. Under about 90 ms it returns at once. Over that, it awaits
  the scene tree's `process_frame` signal and starts the clock again.
- Use it between the steps of a load and every few rows of a long loop.
- Nothing in the level may run meanwhile: keep it hidden, with its processing off, until the load is done.
- While working on it, print every stretch between two calls that is longer than 15 ms. Those are the next ones to split.

## 7. A level's first draw in parts

- Behind the loading screen, hide the level's visible children and remember them, then make the level itself visible.
- Start with the first eight, wait one frame, and measure how long that frame took.
- If it took under half of the slice (about 90 ms), double the number for the next frame. If it took longer than the slice,
  halve it, but never go below one.
- Continue until all are shown. Check that each child still exists before touching it, and leave alone the children that
  were hidden to begin with.

## 8. Scenes held, not read again

- A scene that is loaded, used once and not kept is freed. The next use reads and parses the file again.
- Keep a static dictionary from path to `PackedScene`, and load a path only the first time.
- Shapes and materials inside a scene are shared by its instances: duplicate one before changing it.

## 9. The renderer's own video memory, taken early

Make a node that is added behind the loading screen and frees itself after three frames. The node does two things:

- **It asks for the copy of the screen.** A canvas layer with one `BackBufferCopy` in rect mode, one pixel in size, is enough
  to make the renderer create it. The copy lasts until the window changes size, so ask again after that. Skip this when
  nothing in the game reads the screen.
- **The node takes canvas buffers.** Each small `SubViewport` (2 by 2 pixels, 3D off, updated once) takes one set. Three times the
  canvases the game draws, less the ones the window draws itself, is enough (24 was right for one game).

Each set takes the item buffer setting times 128 bytes: 1 MB at 8192, 8 MB at 65536. With a big buffer, leave the canvases
out. This helps only in a windowed run. Prove it: log the texture and buffer memory a frame before and after, in play.
