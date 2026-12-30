# Changelog

## 1.3.0

New, measuring:
- The history of a level as two charts, the average speed and the longest freeze, version by version, and how to draw them so
  that they do not flatter the game.

## 1.2.0

Fixed:
- Drawing recipe: a quad with a colour a point now matches `draw_polygon` whichever way its corners run, and also when it is
  not convex. Before, one direction gave a different gradient.
- Drawing recipe: it now says that the batched disc does not stand in for a smoothed circle or an outline.
- Frame meter: a level that did not load is reported as a failed run. Before, the empty window was logged as a very fast level.
- Frame meter: GPU time is summed over every viewport, no longer printed beside a slow frame it does not belong to, and left out
  where the driver has no timer (ANGLE, the web).
- Picture comparison: the result now tells apart the same, different and not compared, and transparency counts.
- Physics interpolation is the project's own choice, with its small delay named. Before, the advice was to have it on.

New, eight cases, each with its symptom, check, fix and proof:
- A long frame after tile layers are built, which no script explains.
- A small change to a level that redraws a big area.
- Sheets made again at every load.
- A game that takes seconds to close.
- A cache that goes stale only in exported builds.
- A physics body with many shapes.
- Fast shots that ask about everything on the level.
- A level generator that throws levels away.

New, drawing and loading:
- Particles: the first `GPUParticles2D` can freeze a game on ANGLE and in a browser.
- Warming a material: lit and unlit, and each kind of drawing, are separate shader programs, and the material has to stay loaded.
- ANGLE: how to test the first start that a new player gets, and which players the engine puts on ANGLE by itself.
- Tile layers: with Y-sort on, a layer ignores its quadrant size and draws whole rows.
- A `MultiMesh` is drawn whole, so make one for each part of the map.
- Threaded loads that nobody takes stay in memory.
- Pictures bigger than they are ever shown.

New, measuring:
- The physics step and the physics ticks a frame, and why to run once without the fixed step.
- How a measuring script reaches the game's autoloads.
- How to tell a slow load from a busy machine, and what makes two runs of one build drift apart.
- A tool that was written and proven once stays in the project for the next session.

New, web and Godot 4.8:
- Music in a pack of its own, fetched after the start; the first play of a long track; what the `size_extra` build level is
  worth.
- The names of the new physics queries, the 2D editor's draw call panel, fast mice on Windows.

## 1.1

New:
- Three ready scenarios: find out why it is slow, review before a commit, keep it fast.
- A table of symptoms and where to look first.
- A section on scenes, nodes, shaders and particles.
- A techniques file: every technique by how much it gave, with numbers, and a list of what was tried and gave nothing.
- A file on Godot 4.8: what carries over from Godot 4.7, what to check when moving, what is not measured yet.
- ANGLE and native OpenGL on Windows: how to compare them, and how to size the canvas item buffer.
- Level loading: a load in slices, a first draw in parts, scenes held in memory, video memory taken before play.
- Lights and shadows: casters as outlines, lit layers in small pieces.
- Browser builds: two engine patches for a faster start, a frame that does not wait for the GPU, a first visit without freezes.
- Measuring: what can fool the meter, how to test the proof itself, how to prove that the game plays the same.

Fixed:
- Thick lines with very sharp corners, and closed lines, now match the engine to the pixel.

Changed:
- The recipes are now written in words, and Claude writes the script for your project.
- The advice on ANGLE, which was "measure and offer", now also says to size the buffer first, because a buffer that is too
  big makes ANGLE look slow.

## 1.0

The first release: finding the cost of a frame, 2D batching, redraw on change, GDScript hot paths, loading, V-Sync, proofs
and a smaller web export.
