# Loading recipes, in words

These go on from the five recipes in the recipes file, and the numbers continue. Each says what to build and which details
matter. Write the GDScript for the user's own project from it: typed, small, and measured before and after.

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
