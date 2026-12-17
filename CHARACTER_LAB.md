# Character Lab

Open **Debug → Character Lab** from the main menu, or run `scenes/characters/character_lab.tscn` with F6. The Lab is local and opens no network session.

| Character | Definition | Stable identity |
| --- | --- | --- |
| Original male student | `assets/characters/male_student.tres` | `main_m_01` |
| Original female student | `assets/characters/female_student.tres` | `main_f_01` |
| Nanako / นานาโกะ | `assets/characters/custom_student/nanako.tres` | `custom_student_01` |
| Mengmeng / เหมิงเหมิง | `assets/characters/imported_student_02/mengmeng.tres` | `custom_student_02` |

The latest character opens first. Switch characters with the dropdown; the chosen animation, paused time and playback settings remain. Search names or filter categories. Each current model offers **150 supplied FBX takes + 36 game-ready clips**. Select a row to play; use Pause, Stop, Loop, the timeline, ±1/30-second steps and speed from -2× to 2×. Negative speed reverses playback. Rest pose clears the previous pose to the skeleton's imported rest transforms. Right-drag to orbit and drag upward with the right mouse button held for a low angle. The wheel zooms toward the face. The camera stays above the studio floor and uses the same orbit during the movement review. P starts/stops the review route and F toggles supported spring hair. Expression selection and procedural mouth motion on talking clips are local.

`CharacterRoster` lists immutable definitions. `CharacterLab` composes the existing neutral studio. `LabPlayback` owns a private AnimationLibrary, clock and eight-clip cache per selected model. Native clips are duplicated; original game resources are never edited. `LabRetargeter` compiles a selected compact `LabMotion` onto the active humanoid skeleton, preserving bone lengths and in-place XZ motion. Body motion is not sent over the network. Main/Debug gameplay and Scene 03 continue to use their existing authority and animation paths.

The archive is a shared 15 Hz quaternion bank (interpolated on playback), about 4.82 MiB for all 150 takes. It stores rest-relative global rotations and normalized vertical hip motion. Source IDs retain folder names so duplicate FBX filenames cannot collide. Original 30 Hz game libraries remain unchanged. Raw FBX and VAR files are offline inputs outside Git/Web exports.

Use **CutePosePack** to hold one of 82 imported poses on any roster character. Select an animation to return to motion playback. Use the **AA** expressions on Nanako or Mengmeng and the adjacent slider to adjust intensity from the 30% default. The older VRM characters use their existing compatible expressions. See [VaM sources](assets/animations/vam_performance/README.md) for attribution and imported data.

For Nanako or Mengmeng, open **ผิวและดวงตา / Appearance** to compare three local skin presets, fourteen eye presets and optional makeup or mouth textures. The look controls preserve the selected pose or animation. See [local appearance packs](assets/characters/lab_looks/README.md).

The expanded **ปรับแต่งตัวละคร / Appearance** panel adds 13 hairstyles from ddaamm, Oeshii, Ramsess and VaMChan. AT5 upper/lower eyelashes are an independent selection. Hair colors can follow the character, use the source colors or use black, brown or rose. The original character hair and each selected garment can be restored through Original. The Riddler skirt and YameteOuji blouse/socks retain their source UVs and use the current character's animation skeleton.

## Current character integration

Nanako uses `Dnaddr.Nanako_v2_P_26_6_30.1.var` skin/makeup and eight valid scalp grooms. Brown eyes retain the requested art setting. She remains Debug's courtyard/Scene 03 heroine. Mengmeng uses the supplied `1797365316` appearance plus `Dnaddr.Mengmeng_P_25_5_26.1.var` skin/makeup and four pink twin-tail grooms. The appearance's short-sleeved school blouse, bow, skirt, choker, sneakers and stockings are reconstructed from their source packages. The two original undergarment meshes (`OriginalBra`, `OriginalUnderwear`) are now bound beneath the opaque uniforms on **both** students from `YameteOuji.Under_BraPanty_SetA01_P.2.var`. Mengmeng's body, hip and blouse are fitted together; a white waist surface under the original hem closes visible gaps without adding a chest panel. Exposed forearms remain. Mengmeng is available in the Lab and as a labelled idle art showcase in Debug Courtyard, left of Nanako. It has a simple static capsule and no E dialogue, schedule or quest/story role. Main remains unchanged.

Both models have 97-joint rigs (54 humanoid mappings plus spring-hair joints), four base facial targets, twelve imported facial targets and the existing 31 authored game motions. Native `.scn` wrappers bind explicit per-character textures. Identical uniform maps can share texture resources; mutable materials and simulation remain instance-local. Names/filenames change while stable identity IDs are retained. Legacy `heroine_*` files are rollback-era assets, excluded from Web; active code uses the named definitions/wrappers.

Quality priority: Windows loads each named character's original 4096px face base and makeup maps losslessly; other native maps retain the 2K VRAM-compressed profile. Web uses 2048px face base/makeup, 768px face normal and smaller secondary maps. Hair is geometry and shader based, not a reduced hair texture; Mengmeng's denser converted guides are the active groom. VN portraits remain separate full-size images.

Mengmeng's converted pink guides keep 284 short static crown locks plus 914 moving strands, finer ribbon cross sections and strand-level shading. Her original blouse surface has a bounded 18 mm lower-front lift and slightly rounder chest fit; it keeps the source topology/UVs and adds no overlay panel. Nanako keeps her fringe but now uses all valid source crown guides, fuller side/tail layers, and source-interpolated nape locks. Her rear scalp overlaps the side ponytail root, with three source-anchored locks covering the lower join. The latest build has 729 fixed and 738 moving Nanako strands on the existing local spring chains. All four gameplay character definitions use bounded inward relaxation for hanging upper arms and the existing clearance envelope for collision avoidance; raised poses retain their authored motion. This is visual pose correction, not mesh-level cloth collision.

## Rebuild and checks

From the repository root with the original OBJ inputs and local VaM dependencies available:

Keep `YameteOuji.Under_BraPanty_SetA01_P.2.var` in the ignored `assets/library/var/source/` folder for offline rebuilding. The committed `.scn` files do not need VaM or this source archive at runtime.

```powershell
# Rebuild Nanako from the original OBJ export and selected source preset.
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --python-exit-code 1 --python tools/build_custom_student.py -- --source-root assets/characters/scene03_custom --output assets/characters/custom_student --identity custom_student_01 --raw-obj --asset-name nanako
# Rebuild Mengmeng from her copied four OBJ/MTL inputs and configured appearance.
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --python-exit-code 1 --python tools/build_custom_student.py -- --source-root assets/characters/imported_student_02 --output assets/characters/imported_student_02 --identity custom_student_02 --raw-obj --asset-name mengmeng
# Apply the imported facial deltas to the freshly built GLBs and regenerate the pose bank.
$python = 'C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe'
& $python tools/import_vam_performance.py --model assets/characters/custom_student/nanako.glb --obj assets/characters/scene03_custom/source/femalecustom.obj --poses
& $python tools/import_vam_performance.py --model assets/characters/imported_student_02/mengmeng.glb --obj assets/characters/imported_student_02/source/femalecustom.obj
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

A scoped pre-hairline snapshot is under `.rollback/nanako_hair_root_20261216/`; the prior hair/blouse snapshot is under `.rollback/nanako_groom_mengmeng_blouse_20261216/`. Restore matching GLB, SCN, profile and builder code together, then reimport. Earlier fit/fall snapshots remain unchanged and predate the named file mapping. No push/deployment is part of this work.

The pre-performance GLBs and SCNs are in `.rollback/vam_performance_base/`.
