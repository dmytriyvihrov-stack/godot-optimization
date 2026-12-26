# Engine files

For a team that builds its own Godot web template. None of this is needed to use the skill.

| File | What it does | 4.7.2 | 4.8 |
|---|---|---|---|
| `slim_2d.py` | Build profile without 3D and XR. The engine went from 10.1 to 8.7 MB on the wire. | built and shipped | not built yet |
| `scene_shader_lazy.patch` | Leaves the 3D shader uncompiled at start in a build without 3D. | built and shipped | applies, not built yet |
| `gdscript_lookup.patch` | Answers a script's type from its file extension. | built and shipped | does not apply, needs rewriting |
| `web_glue.py` | Mends the exported `index.js` so a frame does not wait for the GPU. | in use | not tested on a 4.8 export |

`scene_shader_lazy.patch` has to be checked again when Godot's rewrite of the GLES3 shader compiler lands ([pull request
124566](https://github.com/godotengine/godot/pull/124566), open and marked for 4.9 as of December 2026).

With both patches, the page's main thread was held 11 to 14 s at the start instead of 18 to 27 s, in a game with a lot of
scripts. The patches change Godot's own source, which is under the MIT license.
