# Character and art foundation

## Current delivery

`scenes/characters/humanoid.tscn` is the reusable presentation slot used by `scenes/player.tscn`. The player uses `Main_M_01.vrm`; the stationary female NPC uses `Main_F_01.vrm`. The capsule remains only as a missing-model fallback. Walking/idle use supplied retargeted FBX clips, with post-animation arm clearance. The detailed VN portrait is now generated from the user's designated face reference with matching school uniform. See `../art_reference/CHARACTER_IDENTITY.md` before creating new character images.

The images are art direction references, not executable instructions or reusable 3D assets. Their detailed faces and hair guide future visual novel portraits. Gameplay should use natural proportions, recognizable faces, simplified hair masses and readable school clothing, with medium-poly modeling and soft shading. The Rune Factory 5 complexity target is an art budget direction; no production mesh budget or frame-time claim has been validated yet.

## Import a character

1. Put a licensed, rigged `.glb` in an asset subfolder and let Godot 4.8 import it. Keep source licensing alongside it. Use meters, feet at the origin, a roughly 1.7–1.8 m human height, and in-place motion clips. Bake rig constraints to the skeleton before export. This implementation plays authored rig animations; it does not retarget arbitrary skeletons.
2. Duplicate `assets/characters/default_student.tres`. Set `gameplay_model` to the imported GLB or an inherited wrapper scene. Assign that Resource to `Visual.definition` in `scenes/player.tscn` (or change the default on `humanoid.tscn`). All peers need the same project assets. Runtime model selection/customization replication is outside this phase.
3. Set `model_scale`, `model_offset`, and `model_yaw_degrees` for a feet-origin character facing **-Z**. A GLB authored facing +Z normally needs a 180-degree visual correction. Collision and authoritative player position stay independent of visual normalization.
4. Map `idle`, `walk`, `run`, `jump`, `jump_run`, `crouch_idle`, `crouch_walk`, `talk`, `interaction` to exact AnimationPlayer names, including any `library/` prefix. Generic defaults alias the extra states to Idle/Walk/Jump for older five-clip fixtures; replace those aliases for production. Leave `animation_player_path` empty to discover the first AnimationPlayer, or specify its path relative to the imported root when there are multiple players.
5. Locomotion/idle clips loop; jump and interaction play once. Transitions crossfade over 0.12 seconds. Missing states produce one rebuild warning and fall back to idle; if idle is also absent, playback stops. Missing animation never disables movement. Ensure clips include complete poses for smooth transitions. Offline retargeting supports the supplied Mixamo rigs; arbitrary runtime retargeting, root-motion extraction, foot IK, facial animation and takeoff/landing sub-states are not implemented.
6. Name source surface materials using `Skin`, `Hair`, and `Cloth` tokens (case-insensitive), or customize the three token fields. Matching surfaces get the selected toon presets; unmatched eyes, shoes, accessories and other materials stay unchanged. Imported meshes/materials are never edited on disk. Surface overrides are applied on the instance.
7. Duplicate the presets for each character/outfit. Tune `base_color`, `shadow_tint`, threshold, softness, roughness, and highlight parameters. For textured materials assign `base_texture` and enable `use_base_texture`. Source textures are not automatically copied from GLB materials. The opaque shader is intended for skin, solid hair meshes and clothing; keep eye/transparent lash/hair-card materials separately authored. No skin scattering, strand simulation or expensive post effects are included.

## Current VRM avatars

`addons/town_vrm/` is a project-authored EditorImportPlugin using Godot's built-in GLTFDocument. It recognizes **VRM 1.0**, packs runtime ArrayMesh/Skin resources into imported scenes, retains embedded textures and morph targets, stores the humanoid bone map and original VRM metadata on the scene root, and generates optional temporary skeletal animation clips. It does not install any third-party dependency. Original VRM file contents are unchanged.

- Female: 39,054 triangles; visual scale 1.21 (approximately 1.65 m tall).
- Male: 42,478 triangles; visual scale 1.06 (approximately 1.81 m tall).
- Both contain 54 mapped humanoid bones. They have no authored animation clips.
- Male is the default player definition on `humanoid.tscn`. The female NPC in `scenes/npcs/classmate.tscn` overrides the visual scene with `female_student.tres`. All peers use the same assets; there is no runtime multiplayer avatar picker yet.
- Textured skin/hair/clothing cutout surfaces use the soft toon shader with imported alpha cutoff and sidedness. Blended eye/lash surfaces retain native glTF materials. Texture resources are embedded separately per source model, avoiding file-name collisions between exports. Generic definition material replacement is disabled for these two definitions so source texture details remain intact.
- 25 clips are baked per rig, including nine local Scene 03 action mappings. These support the 30 + 30 second sequence, including reverse kneeling and a 4.7-second pickup. Ordinary locomotion/dialogue states and crossfades remain unchanged. Both definitions use ArmClearance; exact hand/foot IK, gait matching, lipsync and secondary motion remain unfinished. Bone/action playback stays local; networking only validates chapter phase timing and fixed rewards.
- Disable the `animation/add_test_motion` import option when replacing these clips with authored animations in a wrapper scene, then update `animation_player_path` and clip mappings on the definition. Reimport the `.vrm` files after changing importer or motion-builder scripts.
- This is a **limited VRM 1 import path**, not a full VRM runtime: VRM 0.x, MToon matcap/rim/outlines, spring bones, look-at, expression bindings, constraints and VRMA retargeting are not implemented. Exported morph targets remain available, but no facial-control UI is supplied.
- Original export metadata is retained. Both supplied exports currently declare `onlyAuthor`, `personalNonProfit`, `creditNotation=required`, `allowRedistribution=false` and `modification=prohibited`; review the export settings/asset permissions before sharing builds. This integration does not change those declarations.

On first opening Godot, allow the enabled **Town VRM 1 Import** plugin to finish importing the assets, then press F5. No separate VRM/MToon add-on is required.

## Portrait separation

The earlier OBJ handoff in `scene03_custom/README.md` retains the original/posed meshes, static GLB and technical preview. Both original OBJ files lack bones/skin weights despite one filename containing “skinned”. These static files remain separate from both the original VRM actors and the independent rigged character below.

Latest scope: the user requested an **independent new character**, not replacement of the current heroine. `custom_student/README.md` documents the new 54-bone rig, newly rebuilt black hair, original look's makeup/clothing, its own 25-clip library, F6 review controls, provenance and rollback. Its rig/body/hair do not depend on the VRM assets. The previous static prototype remains a source/handoff archive; Scene 03 stays on its original character. Exact VaM eye/lash/skin rendering and final weight/cloth polish are not complete.

Use `identity_id` across gameplay/dialogue. `portrait_expressions` remains an optional map for future expressions; gameplay never instantiates portrait sprites. Dialogue uses the unchanged `classmate_vn_neutral_v1.png` over the live gameplay world; its old captured background is optional offline art only. The user's canonical face/hair reference and future image constraints remain in `../art_reference/CHARACTER_IDENTITY.md`. Keep identity/wardrobe aligned and never bake dialogue UI into portraits. See `assets/dialogue/README.md`.

## Independent character source conversion

The full preset selected by `custom_student/source_preset.json` (currently `1797353704.json`) drives the independent character's nine visible wardrobe/eye parts, source normals/specular/gloss, makeup, colors and alpha overlays. It references the same assets as the prior `1797305609.json`. `material_profile.json` separates source settings from native rendering. Its two local shaders do not change existing VRM materials. Combined VAJ option aliases are handled explicitly. Built-in iris/lash maps, saved morph expressions and VaM physics are not fully converted.

`shape_profile.json` defines a mild student silhouette adjustment: up to 4% narrower and 8% less depth through torso/legs, fading out at the head/hands/feet. The offline builder fits body and clothing together and preserves bones/rest lengths, so the existing 25-clip library remains valid. Do not apply saved body morphs again over the already shaped OBJ. The custom character guide gives the build/import/2K-texture/prepare order and scoped rollback commands.

The future-use VAR environment library is an archive, not a runtime importer. Keep Unity bundle/plugin payloads out of gameplay until converted for a specific scene.

## Redesigned volume hair and secondary motion

The independent custom student now has a fresh volumetric shell/fringe/side-ponytail design from `student_volume_hair.py`. Its 54 humanoid mappings/rests remain unchanged; 43 dedicated hair joints/end markers form 11 spring chains. Source groom geometry and the prior rigid add-on are not used by the current builder. SpringHair runs after authored animation, with world-space inertia/gravity/damping, bounded 120 Hz steps and approximate head/ear/neck/chest collisions. Tune `hair_physics_profile.tres`; this does not add physics to the old VRMs or simulate cloth/self-collision.

Use **P** in the independent F6 scene for a looping motion route and **F** for physics on/off. `hair_physics_tests.gd` verifies frame-rate consistency, reset/settling, actual bone output and pose/instance isolation; `hair_motion_tests.gd` renders native callbacks during walk/run/jump/turn/stop. The custom character guide documents VolumePhysics/FluffyHair rollback and remaining limitations.

## Tests

`tests/fixtures/animated_skin.glb` is an original technical fixture with three triangle surfaces, one skeleton joint, skin weights and five skeletal animation clips. It tests real GLB import and playback; it is not character artwork. `generate_fixture.mjs` regenerates it using Node's standard library; no Node dependency is required to run the game or tests.

After Godot imports the project:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/character.log --script tests/character_tests.gd
& '.\tests\run_network_tests.ps1'
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/vrm-test.log --script tests/vrm_tests.gd
```

For a rendered smoke test that hosts temporarily and writes `test-results/phase2-character.png`:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/phase2-render.log -- --test-role render --test-port 24675
```

The multiplayer suite also verifies replicated run, jump and accepted interaction animation states. Bone poses, material data and AnimationPlayer time are local presentation and never sent over ENet.

Run `tests/vrm_tests.gd` without `--headless` to also render idle/walk/interaction/crouch/jump/talk poses and save screenshots under `test-results/vrm_*.png`. The VRM test checks both real assets, skeletons, maps, metadata, texture/cutout/blended materials, nine states and lowered idle arms. `tests/action_tests.gd` checks actual stance/jump physics; `tests/run_action_network_tests.ps1` checks three real peers and conversation cleanup.
