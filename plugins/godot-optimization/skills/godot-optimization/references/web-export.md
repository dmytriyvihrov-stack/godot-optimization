# A smaller, faster-loading Godot web export

What a player's browser loads for a Godot web game is `index.wasm` (the engine) and `index.pck` (the game). Hosts like itch
gzip both on the way: a wasm shrinks about four times, a pack hardly at all (its textures are already compressed). So
the pack is cut by finding what does not belong in it, the engine by building it without what the game never uses.

Measured on a 2D game (Godot 4.7, 4 Nov 2026):

| | before | after |
|---|---|---|
| index.wasm raw / on the wire | 38.8 / 10.1 MB | 31.2 / 8.7 MB (engine built without 3D) |
| index.pck raw | 18.5 MB | 7.3 MB (sketches, references and one dead 5 MB atlas left out) |
| load on itch | 21 s | 9 s |

## 1. Measure first

- **The wire**: open the page with the browser's network panel showing and the cache off, and read the transferred size of
  each of the two files: that, not the size on disk, is what a player waits for.
- **The pack by folder**: a `.pck` (format 3 and 4) has its file directory at the u64 offset stored at byte 32; each
  entry is path length (u32), path, offset (u64), size (u64), md5 (16 bytes), flags (u32). Files under
  `.godot/imported/` map back to their source through the `*.import` files (`path="res://.godot/imported/..."`). Sum by
  top folder: one file or folder is often a third of the pack.
- **The engine**: the compressed size of the engine file inside Godot's official web export template is the baseline.

## 2. Cut the pack

- Put every folder the game never loads (concept art, references, tests, tools, dev scenes) into **every** export
  preset's `exclude_filter` in `export_presets.cfg`, so desktop builds gain too.
- Prove a file is unused before cutting: search its name in every `.gd`, `.tscn`, `.tres`, `.json` outside tests and
  tools (a comment does not count; watch for paths built from strings, `"res://data/%s.json" % name`).
- Then prove it at run time: move the file out of the project, run the game over what would draw it, look at the
  picture and the log, move it back.
- Add a size check to the build script that refuses a pack over a budget and names the folders that grew.

## 3. A slim engine (web export template from source)

- This is a step for the game's owner to agree to first: it needs Godot's source at the exact version of the editor and the
  compiler version Godot itself uses for that release. Godot's documentation on compiling for the web has the steps.
  Keep all of it outside the game's repo.
- Match the official template you replace: threaded or not, 32-bit WebAssembly, the release target.
- A build profile for a 2D game can drop 3D and everything only 3D uses: the `disable_3d` option, and modules such as Jolt, CSG,
  GridMap, glTF, FBX, OpenXR, WebXR, mobile VR, lightmapper, raycast, xatlas, vhacd, meshoptimizer, mono. Bigger cuts
  (networking, unused media formats, the advanced text server) save more but are a decision for the game's owner.
- **Prove nothing used was dropped**: collect every `GDCLASS(Name,` from the folders and modules the profile removes,
  and every capitalised identifier in the game's `.gd` / `.tscn` / `.tres` / `project.godot`; the intersection must be
  empty. `SubViewport` is core, not 3D.
- **Save size, not speed.** The same engine built for speed (`-O3`) was 2 MB bigger on the wire and gave no gain in the start
  or the frame. Setting it in a profile alone does nothing: the web platform's own flags win over a profile, so it has
  to be on the build command itself.
- The first build takes about 40 minutes; the final LTO link and wasm-opt are single-threaded. Run it on the charger,
  in the background. Point the web preset's `custom_template/release` at the built zip.
- Test in a browser from a local server that sends the isolation headers a threaded build needs (Godot's source has a small
  one for this), and export the same commit with the official template beside
  it for comparison.

## 4. Two engine patches for a faster start

Both are for a team that already builds its own engine. The page's main thread was held 18 to 27 s at the start before
them and 11 to 14 s after (three pairs, first visits, on a later build than the table at the top). The repository named in this plugin's homepage has the profile and
both patches as files.

- **The 3D shader compiled at start.** The Compatibility renderer binds its 3D scene shader once while starting, so that
  the first 3D draw has no hitch. In a browser on Windows that took about 11 s of every visit, and a page has no shader
  cache. In a build without 3D, leave that one call out when `_3D_DISABLED` is defined. If anything did draw in 3D, the
  shader would compile on first use, a path the engine already has.
- **A script's type looked up through every loader.** The GDScript analyzer and compiler asked the resource loader for a
  file's type at each use of an autoload or a global class: thousands of times in a big project, and each question went
  through all the file loaders. Answer "GDScript" from the file's `gd` or `gdc` extension and ask the loaders only for
  anything else. About 2 s of the start.
- What is left after them is compiling the game's own scripts. Only fewer scripts loaded at the start would shorten it.
- Keep each patch as a file with its reason in it, and have the build put the source back to the release's tag before
  applying them: then a build is always that release plus exactly those patches.

## 5. The browser's frame

- **One question that waits for the GPU.** Emscripten copies each frame onto the page's canvas, and before that it asks
  WebGL for the scissor test's state with `getParameter`. Chrome and Edge answer that by waiting for the GPU to finish the
  whole frame. Asking with `isEnabled` gives the same answer from the browser's own memory. The title's busy time went from
  9 to 12 ms down to 5 to 6, a level's start from 13 to 15 ms down to 9 to 12, and 600 frames compared gave the same answer.
  Make the change in the exported JavaScript file after each export, and let the build fail if the text to replace is not
  found.
- The same goes for the game: nothing that reads state or pixels back from WebGL each frame.
- **Scripts and physics run about 2.5 times slower** than on the desktop. A physics tick of 7 ms there passes a 60th of a
  second here, and then the engine runs up to 8 catch-up ticks a frame: 4 to 7 frames a second. Log the ticks a frame.
- **Measure in a real browser window in front**, with the game's own log of its busy time. A page without focus or in a
  hidden pane is paced by a timer.

## 6. A first visit

- A threaded build has **one worker for low-priority tasks**. One long task there held every
  queued texture load behind it for about a minute.
- **Never spin or wait on a queued threaded load** in a browser: the page stood still for 64 s. Load that one picture
  apart, with the cache mode that ignores the queued one.
- High priority is not a way out either: four warm-up tasks at once took the page to 7 or 8 frames a second. One at a time
  held 56.
- Test with a fresh browser profile. A second visit hides all of this.

## 7. Exported builds hide their own errors

A script that uses a class from a folder the export excludes compiles in the editor and fails only in the export.
After any change to the filters, open the exported build and read the first `Parse Error` in the console: "Identifier X
not declared" means X lives somewhere the export does not carry.

## 8. On itch

- itch extracts an upload for a few minutes after a push. Do not open the new build's big files at their plain URL
  before it is ready: the CDN can cache the 404 that answers the first request for 15 to 20 minutes, for everyone.
  Poll with a query string (cached apart) a minute apart at most, then open the page.
- Further cuts: a thread-free build (`variant/thread_support=false`, no isolation headers needed, check the sound under
  load), and a cold and a warm load timed in the browser's DevTools (cache off, throttled network).
