# Godot Optimization

A skill that finds out why a Godot 4 game is slow and makes it faster without changing how it looks or plays. Claude checks
the machine, measures, splits the frame until the cost has a name, cuts it, and proves that the picture stayed the same.

Three things to ask for:

- "My game drops to 40 FPS on one level. Find out why."
- "Check this script, scene or shader for speed before I commit it."
- "Set up a benchmark, so I notice when a change makes the game slower."

The skill covers 2D drawing and draw calls, GDScript, nodes, shaders, 2D lights and shadows, physics, scene and level loading, web
exports, and moving from Godot 4.7 to 4.8. The advice on drawing is for the Compatibility renderer. Claude never trades the look or the
feel for speed without asking you.

The plugin is text only, collects no data and connects to nothing.

This skill grew out of the work on my own game, Doomed Goat.
