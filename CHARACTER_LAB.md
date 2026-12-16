# Character Lab

Open **Debug → Character Lab** from the main menu, or run `scenes/characters/character_lab.tscn` with F6. The Lab is local and opens no network session.

| Character | Definition | Stable identity |
| --- | --- | --- |
| Original male student | `assets/characters/male_student.tres` | `main_m_01` |
| Original female student | `assets/characters/female_student.tres` | `main_f_01` |
| Nanako / นานาโกะ | `assets/characters/custom_student/nanako.tres` | `custom_student_01` |
| Mengmeng / เหมิงเหมิง | `assets/characters/imported_student_02/mengmeng.tres` | `custom_student_02` |

The latest character opens first. Switch characters with the dropdown; the chosen animation, paused time and playback settings remain. Search names or filter categories. Each current model offers **150 supplied FBX takes + 36 game-ready clips**. Select a row to play; use Pause, Stop, Loop, the timeline, ±1/30-second steps and speed from -2× to 2×. Negative speed reverses playback. Rest pose clears the previous pose to the skeleton's imported rest transforms. Right-drag orbits; the wheel zooms toward the face. P starts/stops the movement/hair review route; F toggles supported spring hair. Expression selection and procedural mouth motion on talking clips are local.

`CharacterRoster` lists immutable definitions. `CharacterLab` composes the existing neutral studio. `LabPlayback` owns a private AnimationLibrary, clock and eight-clip cache per selected model. Native clips are duplicated; original game resources are never edited. `LabRetargeter` compiles a selected compact `LabMotion` onto the active humanoid skeleton, preserving bone lengths and in-place XZ motion. Body motion is not sent over the network. Main/Debug gameplay and Scene 03 continue to use their existing authority and animation paths.

The archive is a shared 15 Hz quaternion bank (interpolated on playback), about 4.82 MiB for all 150 takes. It stores rest-relative global rotations and normalized vertical hip motion. Source IDs retain folder names so duplicate FBX filenames cannot collide. Original 30 Hz game libraries remain unchanged. Raw FBX and VAR files are offline inputs outside Git/Web exports.

## Current character integration

Nanako uses `Dnaddr.Nanako_v2_P_26_6_30.1.var` skin/makeup and eight valid scalp grooms. Brown eyes retain the requested art setting. She remains Debug's courtyard/Scene 03 heroine. Mengmeng uses the supplied `1797365316` appearance plus `Dnaddr.Mengmeng_P_25_5_26.1.var` skin/makeup and four pink twin-tail grooms. The appearance's short-sleeved school blouse, bow, skirt, choker, sneakers and stockings are reconstructed from their source packages. Exposed forearms are retained, and the original shirt hem is fitted into the waistband without a new overlay. Mengmeng is available in the Lab and as a labelled idle art showcase in Debug Courtyard, left of Nanako. It has a simple static capsule and no E dialogue, schedule or quest/story role. Main remains unchanged.

Both models have fresh 97-joint rigs (54 humanoid mappings plus spring-hair joints), four procedural facial targets and the existing 31 authored game motions. Native `.scn` wrappers bind explicit per-character textures. Identical uniform maps can share texture resources; mutable materials and simulation remain instance-local. Names/filenames change while stable identity IDs are retained. Legacy `heroine_*` files are rollback-era assets, excluded from Web; active code uses the named definitions/wrappers.

## Rebuild and checks

From the repository root with the original OBJ inputs and local VaM dependencies available:

```powershell
# Rebuild Mengmeng from her copied four OBJ/MTL inputs and configured appearance.
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --python-exit-code 1 --python tools/build_custom_student.py -- --source-root assets/characters/imported_student_02 --output assets/characters/imported_student_02 --identity custom_student_02 --raw-obj --asset-name mengmeng
# Default builder output/source remain Nanako; see her source_preset.json.
godot --headless --editor --path . --import
./tools/configure_student_textures.ps1 -TargetDir assets/characters/imported_student_02
godot --headless --editor --path . --import
godot --headless --path . --script tools/prepare_named_students.gd
godot --headless --path . --script tests/character_lab_tests.gd
godot --headless --path . --script tests/lab_archive_tests.gd
godot --path . --script tests/named_student_tests.gd
```

`tools/bake_lab_motions.gd` regenerates the shared bank from all locally archived FBX files. `tools/compact_student_glb.py` removes embedded images from an already-built GLB without changing geometry, rig or morphs; native wrappers bind the external maps. Committed runtime assets need neither Blender nor VaM to play.

Limits: automatic skin/skirt weights and ribbon hair need artist polish. Approximate local spring collisions are not VaM physics, cloth simulation or strand self-collision. OBJ bodies already contain their exported shape; arbitrary VaM VMB morph stacks, saved pose, plugins and render effects are not replayed. Built-in VaM iris patterns are approximated with the configured color. Paired animations preview a single actor, without props, partner alignment or gameplay mechanics; the Lab explicitly labels them. The custom models' fingers currently follow the wrist. Finite-pose archive tests do not establish perfect foot/contact/cloth quality for every take. Portraits remain separate assets; no portrait from another identity is assigned to Mengmeng.

A local pre-integration snapshot is under `.rollback/var_character_integration_20261216/`. Earlier fit/fall snapshots remain unchanged and predate the named file mapping. Restore an earlier Git checkpoint together with its paths; do not apply only an old mesh to a new wrapper. No push/deployment is part of this work.
