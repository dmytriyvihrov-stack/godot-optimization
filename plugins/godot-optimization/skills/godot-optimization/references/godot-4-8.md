# Godot 4.8: what carries over from 4.7

The techniques in this skill were found and proven on Godot 4.7. The game they come from then moved to 4.8 with all of
them in place, and the loading work was taken further there.

## What was checked

- No script, scene or resource of that game had to change. Its test suite gave the same results, and its state stayed
  the same on three levels. The picture was nearly the same, at most 1,032 of 921,600 pixels different.
- The source of the Compatibility 2D renderer was compared between 4.7 (patch 2) and 4.8. The canvas culling file has the same
  text. The canvas renderer differs only in how global shader uniforms are passed, so the advice on batching, redraw keys,
  lights and the item buffer applies to both.
- **Not measured**: the same level on 4.7 against 4.8, so do not promise a speed-up from the upgrade alone.
- **Not built yet**: a slim web engine on 4.8. What is known about it is below.

## Before moving a game

1. Finish and commit open work, then take the baseline on 4.7: benchmark lines, screenshots of fixed frames, a log of the
   game's state.
2. Then open the project in 4.8 on a copy. Import files gain new keys, so expect many changed files that mean nothing: commit
   them on their own.
3. Repeat the same benchmark, screenshots and state log, and compare.
4. Add the 4.8 export templates and test an exported build as well as the editor.

## What can catch a game out

- **Alt+Enter toggles fullscreen by default.** If the game has its own shortcut, both fire; to turn it off, find
  `enable_toggle_fullscreen_shortcut` in the project settings, in the window size group under Display.
- **Focus in menus with a gamepad or keyboard**: in one game the neighbour picked between equally near buttons changed. Walk
  every menu with the arrow keys, and set the focus neighbours by hand where it matters.
- **A custom engine build**: the tile map code is a module of its own in 4.8. A build profile that switches off
  everything it does not know will remove it.

## Worth trying on 4.8, not measured here

From the release notes:
- Physics queries that write into a result object you keep, instead of making a new dictionary for each ray. This matters to
  a game that casts hundreds of rays a frame. They are on the space state, 2D and 3D: `intersect_ray_into`,
  `intersect_point_into`, `intersect_shape_into`, `cast_motion_into`, `collide_shape_into` and `get_rest_info_into`. Make the
  result object once and reuse it.
- On Windows, moving a mouse of 2000 Hz or more no longer slows the game.
- The 2D editor has the panels that only the 3D editor had, with draw calls and frame time, in the View menu above the scene.
  Use them for a first look at what splits a batch, and take the final number in the running game.
- Removing many child nodes from one parent is much faster.
- Reading and writing object properties is faster.

Measure each on your own game before relying on it.

## The slim web engine on 4.8

- It needs the Emscripten version that release was built with: 6.0 patch 12, where Godot 4.7 patch 2 used 4.0
  patch 11.
- The engine change that leaves the 3D shader uncompiled at start (the web export file, section 4) carries over to 4.8 as it was.
- The change to the script compiler's lookups does not carry over and has to be made again for 4.8.
- The slow question in the browser's frame copy is still in Emscripten 6 (the web export file, section 5).
- A web template must match the editor's version exactly. Until a 4.8 one is built, use the official template or keep
  exporting the web build from 4.7.
