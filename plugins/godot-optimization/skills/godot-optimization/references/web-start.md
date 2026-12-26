# A faster start and frame for a Godot web build

This goes on from the web export file: what holds the page after the download is done.

## 1. Two engine patches for a faster start

Both are for a team that already builds its own engine. The page's main thread was held 18 to 27 s at the start before
them and 11 to 14 s after (three pairs, first visits, on a later build than the table in the web export file).

- **The 3D shader compiled at start.** The Compatibility renderer binds its 3D scene shader once while starting, so that
  the first 3D draw has no hitch. On Windows, in a browser, that took about 11 s of every visit, and a page has no shader
  cache. For a build without 3D, leave that one call out when `_3D_DISABLED` is defined. If anything did draw in 3D, the
  shader would compile on first use, a path the engine already has.
- **A script's type looked up through every loader.** The GDScript analyzer and compiler asked the resource loader for a
  file's type at each use of an autoload or a global class: thousands of times in a big project, and each question went
  through all the file loaders. Answer "GDScript" from the file's `gd` or `gdc` extension and ask the loaders only for
  anything else. About 2 s of the start.
- What is left after them is compiling the game's own scripts. Only fewer scripts loaded at the start would shorten it.
- Keep each patch as a file with its reason in it, and have the build put the source back to the release's tag before
  applying them: then a build is always that release plus exactly those patches.

## 2. The browser's frame

- **One question that waits for the GPU.** Emscripten copies each frame onto the page's canvas, and before that it asks
  WebGL for the scissor test's state with `getParameter`. Both Chrome and Edge answer that by waiting for the GPU to finish the
  whole frame. Asking with `isEnabled` gives the same answer from the browser's own memory. The title's busy time went from
  9 to 12 ms down to 5 to 6, a level's start from 13 to 15 ms down to 9 to 12, and 600 frames compared gave the same answer.
  Make the change in the exported JavaScript file after each export, and let the build fail if the text to replace is not
  found.
- The same goes for the game: nothing that reads state or pixels back from WebGL each frame.
- **Scripts and physics run about 2.5 times slower** than on the desktop. A physics tick of 7 ms there passes a 60th of a
  second here, and then the engine runs up to 8 catch-up ticks a frame: 4 to 7 frames a second. Log the ticks a frame.
- **Measure in a real browser window in front**, with the game's own log of its busy time. A page without focus or in a
  hidden pane is paced by a timer.

## 3. A first visit

- A threaded build has **one worker for low-priority tasks**. A long task there held every
  queued texture load behind it for about a minute.
- **Never spin or wait on a queued threaded load** in a browser: the page stood still for 64 s. Load that one picture
  apart, with the cache mode that ignores the queued one.
- High priority is not a way out either: four warm-up tasks at once took the page to 7 or 8 frames a second. Taken one at a time, they
  held 56.
- Test with a fresh browser profile. A second visit hides all of this.
