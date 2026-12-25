# Changelog

## 1.1.6

- Two of the skill's own files are now named without their extension. No change to the advice.

## 1.1.5

- A clearer short description. The author's repository is now named in words. No change to the advice.

## 1.1.4

- The short description as in 1.0.4. No change to the skill itself.

## 1.1.3

- A few phrases in the techniques file made plainer. No change to the advice.

## 1.1.2

- The name shown in the directory stays as it was. No change to the skill itself.

## 1.1.1

- Three ready scenarios: find out why it is slow, review before a commit, keep it fast.
- A table of symptoms and where to look first.
- A section on scenes, nodes, shaders and particles.
- Fixed: thick lines with very sharp corners, and closed lines, now match the engine to the pixel.
- The recipes are now written in words, and Claude writes the script for your project. The author's own scripts are in the
  repository.

## 1.1.0

New:
- A techniques file: every technique by how much it gave, with numbers, and a list of what was tried and gave nothing.
- A file on Godot 4.8: what carries over from Godot 4.7, what to check when moving, what is not measured yet.
- ANGLE and native OpenGL on Windows: how to compare them, and how to size the canvas item buffer.
- Level loading: a load in slices, a first draw in parts, scenes held in memory, video memory taken before play.
- Lights and shadows: casters as outlines, lit layers in small pieces.
- Web: two engine patches for a faster start, a frame that does not wait for the GPU, a first visit without freezes.
- Measuring: what can fool the meter, how to test the proof itself, how to prove that the game plays the same.

Changed:
- The advice on ANGLE. It was "measure and offer". It now also says to size the buffer first, because a buffer that is too
  big makes ANGLE look slow.

## 1.0

The first release: finding the cost of a frame, 2D batching, redraw on change, GDScript hot paths, loading, V-Sync, proofs
and a smaller web export.
