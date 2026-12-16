# Nanako / นานาโกะ — current named integration

Active definition/model files are **nanako.tres**, **nanako.glb** and **nanako.scn**; stable identity remains `custom_student_01`. Debug courtyard/Scene 03 and the original F6 review now reference `nanako.tres`. The requested **Dnaddr.Nanako_v2_P_26_6_30.1.var** supplies skin/makeup and scalp grooms; native spring chains replace VaM simulation. The original `OriginalBra` and `OriginalUnderwear` from **YameteOuji.Under_BraPanty_SetA01_P.2** are fitted under the opaque uniform. Brown eyes and the separate black-haired VN portraits remain. The latest source-guide conversion keeps her fringe, increases side/tail volume and fills the rear nape gap with locks interpolated between the source guides. It retains the same 11 local spring chains. Old `heroine_*` files and older instructions below are retained for rollback context; active regeneration uses `tools/prepare_named_students.gd` (legacy prepare commands delegate to it). See [Character Lab](../../../CHARACTER_LAB.md) for current controls, rebuilding, source limits and tests.

The current hairline pass adds a smooth overlap to the rear scalp beside the side ponytail and three short source-anchored locks beneath it. The close-up capture is `test-results/nanako_hair_root.png`; the face and separate VN portraits remain unchanged.

# Custom Student 01 — independent character

This character uses the user's OBJ/MTL and matching local VaM assets. **Debug mode now casts her as the courtyard classmate and Scene 03 heroine**, with her own VN portrait set. Main mode retains the original VRM cast; the male player is unchanged in both modes. It contains no old VRM body, skeleton or hair. Its detailed VN sprites remain separate assets linked to this identity.

## Assets and source look

- `heroine_skinned.glb`: meter-scale skinned character, feet origin, **54 Student_* humanoid bones plus 43 hair joints/end markers**, original body, newly designed volume hair and **nine visible VAR parts**: blouse, ribbon, skirt, loafers, stockings and four eye overlays. The historical filename does not determine the identity, `custom_student_01`.
- `heroine_runtime.tscn` / `heroine_definition.tres`: native wrapper, humanoid metadata, materials and own animation library. The same presentation component used by the game plays this character.
- `heroine_animations.res`: 25 supplied FBX motions retargeted to this skeleton. Root X/Z travel is removed. Joint paths and rest lengths are unchanged by the latest shape adjustment, so rebaking was unnecessary.
- `dcc/heroine_editable.blend`: editable rig/weights/geometry and packed images. The full weighted body is hidden and excluded from export; covered skin is removed from the runtime mesh. `.gdignore` excludes DCC files from Godot import.
- `shape_profile.json`: reproducible, nonsexual student fit. Width is reduced up to **4%** and depth up to **8%** across the torso/legs, with smooth fades preserving face, head, hands, feet and height. The same field fits body and clothes together; bones are unchanged. This is a mild proportion adjustment, not anatomical sculpting.
- `material_profile.json`: decoded source material options/maps. `shaders/source_surface.gdshader` and `source_overlay.gdshader` are isolated stylized PBR shaders; `tools/student_material_builder.gd` prepares their native instances.
- `textures/`: original image copies. Current Windows imports keep face base/makeup at lossless 4K and other maps at 2K VRAM compressed with mipmaps. Original image resolution is retained on disk.
- `vam_source/manifest.json`: original package entries, SHA256 and declared licenses. `source_preset.json` selects the current `Saves/Person/full/1797353704.json`; `vam_source/full_preset.json` is its exact copy. Its audit verifies 120 direct targets in local packages. Earlier 1797305609 audits remain historical records.

The source face diffuse and separate UV makeup decal are active. Body/clothing normals, specular/gloss maps, source colors, stocking transparency and eye masks/reflection are converted. VAJ `MaterialCombined` options are resolved even when the VAB mesh uses another material name. Stockings and eye overlays use separate transparent surfaces. No VaM plugin or executable is run.

Earlier hair passes used an OBJ scalp cap, source guides and an authored ponytail; revisions 2–4 are retained below as history/rollback references. Current revision 5 uses the fresh volume design described later, with the source hair palette. No donor VRM geometry is merged, and exact VaM strand rendering is not reproduced.

Head-fit revision 2 restricts the cap to Face/Head scalp surfaces, clips a continuous hairline and excludes all ear polygons. The previous coordinate-only mask mistakenly copied 748 ear faces into black hair; skin materials were already correct. Only one source fringe and shallow scalp-flow details are meshed; duplicate side/curl/nape/ponytail grooms are omitted. Temple locks sit in front of the ears, and a closed tapered tail anchors to the actual scalp. Softer highlights reduce the former plastic/ribbed appearance. Hair remains rigid to the head.

Revision 3 restored the side mass that revision 2 trimmed too far back: a continuous temple/rear-ear hairline, fuller face-framing locks and separate narrow locks behind each ear. Ear surfaces remain excluded. Profile tests check side-hair coverage as well as skin-colored ears, using triangle-interior samples for the coarser rear-head mesh. The previous short-side result is preserved as HeadFix; captures for revision 3 use `reference/side_hair_*`.

Revision 4 adds **80 loose clumps** in a separate `NewLooseHair` mesh: 40 short layered nape locks, 20 shallow sweeps toward the ponytail, eight small crown wisps and 12 slender outer ponytail locks. `tools/student_loose_hair.py` builds them from the scalp/tail anchors. Mixed lengths, tapered widths and curved tips soften the rear silhouette. It shares the existing head rig and hair color preset, adding one mesh with one surface and no new runtime simulation. Render tests hide the new component alone for an actual before/after comparison, then hide both hair components for ear-skin checks. Current captures use `reference/fluffy_hair_*`.

## Current hairstyle — volume and spring physics (revision 5)

`tools/student_volume_hair.py` designs the entire hairstyle anew: an inflated scalp shell with rounded ear openings, overlapping fringe lobes, face-framing locks, gathered rear volume and a four-lobe side ponytail. Earlier groom strips and the 80-clump add-on are not used in this build. Black color, fringe/side-ponytail identity, face, makeup and wardrobe are retained. There are still two hair mesh components for material binding and review.

The rig now has **97 bones: the unchanged 54 humanoid mappings plus 43 hair joints/end markers in 11 chains**. Original motion tracks address the same humanoid bone names, so the 25-clip library is unchanged. `SpringHair` is an instance-local SkeletonModifier3D packed only into this custom model; it runs after authored animation. World-space Verlet particles react to actual root/head translation/rotation, with gravity, damping, spring targets, segment-length/bend limits and approximate head/ear/neck/chest ellipsoid collisions. A fixed 120 Hz step, bounded catch-up and teleport/hitch reset keep it stable. No hair poses or velocities are replicated.

Tune the four chain types in `hair_physics_profile.tres` (stiffness, damping, gravity, maximum bend). Particle state is private per actor. This is spring-chain secondary motion, not per-strand soft-body physics; no hair self-collision, exact mesh/cloth collision or wind simulation is claimed. Extreme poses can still intersect.

## Latest supplied preset — 1797353704

The new preset is now the active wardrobe/skin/makeup/material source, selected in `source_preset.json` rather than hardcoded in the builder. Its 11 clothing references, 10 hair references, textures and material options match 1797305609 exactly; visible art therefore stays the same. The meaningful changes are saved pose/wind/cloth forces and transient morph state, which remain source data rather than replacing game animation or native physics.

`tools/apply_student_preset.py` audits all 120 direct targets and permits a no-rebake application only when source references/materials are equivalent. It preserves GLB/Blend/25-clip/portrait/spring-profile bytes, updates the extraction/provenance and material profile, then the normal prepare tool rebuilds native material/runtime metadata. A changed wardrobe/skin source requires a full art review/build instead. `vam_source/PRESET_1797353704.md` and its JSON audit explain exactly what is applied. The source JPG is stored as `reference/preset_1797353704.jpg`.

VaM groom guides/settings are retained, while the current authored volume hairstyle and Godot spring chains remain in use. The preset is not a native GLB/rig or a direct port of VaM's strand/cloth/skin renderer.

## Run and rebuild

F5 opens the two-mode menu. Select **Debug → Scene 03** for the full new-character plot, **Debug Courtyard** to approach her and press E, **Portrait Preview** for her 3-pose conversation, or **Character Lab** for the independent rig/motion review. The lab has a Back to menu button. Diagnostics, story replay and the experimental inventory are shown only in Debug. Host mode is sent before joiners instantiate the world, so all players share the same cast.

The browser includes this runtime character. A project-authored export plugin creates compressed, remapped Web-only textures: face base/makeup 2K, face normals 768px and other source maps smaller. Original images, native 4K face imports, GLB, animation clips and spring simulation are unchanged; VN PNGs stay full size. This is a smaller browser art profile, not a source-art rewrite. Mobile/touch performance is not validated.

Open `scenes/characters/custom_student.tscn` and press **F6**. Keys **1–8** select idle, walk, run, talk, kneel, pickup, crouch and jump. Right-drag orbits; wheel zooms. **E** opens the new portrait/dialogue preview; NPC lines show the portrait, player/narration lines and choices use ordinary screen text. This local art preview does not add a gameplay NPC. F5 starts the existing game.

**P** toggles a looping local motion review (walk, run, jump, turn and stop); the camera follows the review actor. **F** toggles hair simulation, restoring the authored pose when disabled. E stops/resets the review before dialogue. This test path is not the authoritative gameplay controller and does not change world time or network state. `tests/hair_physics_tests.gd` checks solver stability/pose isolation; `tests/hair_motion_tests.gd` exercises actual modifier callbacks and captures the moving result.

`portraits/student_neutral_v1.png` remains the neutral fallback. Three new 1024 × 1536 transparent PNGs provide **greeting**, **curious** and **mysterious** poses. The CharacterDefinition and preview conversation share these keys. DialogueEntry's `portrait_expression` selects a sprite; unknown/null keys fall back to the conversation's `portrait`. Changes fade out/in over 0.2 seconds independently of the VN/plain-text mode fade. PLAYER, narration and choices hide the sprite as before. `portraits/GENERATION.md` and `poses_v1_prompts.json` record the built-in imagegen mode, prompts and user references.

For the live school test, open **`scenes/characters/custom_student_dialogue.tscn` and press F6**. Dialogue opens automatically: Enter/E reads on, click the choice, Esc closes; E reopens. It reuses the studio review controls and the existing courtyard/morning lighting in a separate local scene. The original gameplay actors and network session are untouched. `tests/portrait_pose_tests.gd` captures each pose in that courtyard, checks alpha/identity/fallbacks, rapid changes and cancel/reopen.

Blender 5.3.1 and Godot 4.8 were already installed locally. From the project root:

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --python-exit-code 1 --python tools/build_custom_student.py
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --editor --path . --import
& './tools/configure_student_textures.ps1'
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --editor --path . --import
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --script tools/prepare_rigged_heroine.gd
# Only rebake if the skeleton/rest pose or animation sources changed:
# & '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --script tools/bake_custom_heroine.gd
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --script tests/rigged_heroine_tests.gd
```

The offline extractor reads the folder/preset selected in `source_preset.json`. VaM is not needed to play the exported Godot assets. Do not skip texture configuration/reimport before rendering regenerated images.

## Rollback

For only the portrait-pose change, the 11 pre-change source/data/document files are saved with SHA256 in `.rollback/portrait_poses_before_20261216/`. Close Godot, run `tools/restore_student_portraits.ps1 -VerifyOnly`, then omit `-VerifyOnly` to restore. It refuses unknown newer edits, validates all files before writing and leaves new PNGs/test scenes on disk. Reimport/restart Godot afterward. This local backup is separate from the larger character checkpoints below.

Local ZIP/checksum checkpoints are in ignored `.rollback/custom_student_pre_var_20261215/`. **Preset3704** is the latest source-preset application. **VolumePhysics** preserves the spring hairstyle before this source update, **FluffyHair** the rigid loose-clump version, **SideHair** the earlier fuller sides, **HeadFix** the shorter-side ear fix, **Current** the pre-correction version, **PreFit** the pre-slimming full preset, and **BeforeVar** the four-garment version. They cover the independent character, its spring scripts and offline/review fixtures, not the main game. Close Godot before restoring, then reimport/restart:

```powershell
& './tools/restore_student_var_assets.ps1' -Version PreFit -VerifyOnly
& './tools/restore_student_var_assets.ps1' -Version PreFit
# Before the hair/ear fix:
& './tools/restore_student_var_assets.ps1' -Version Current
# Earlier ear fix with shorter side coverage:
& './tools/restore_student_var_assets.ps1' -Version HeadFix
# Latest fuller-side version:
& './tools/restore_student_var_assets.ps1' -Version SideHair
# Latest layered loose-clump version:
& './tools/restore_student_var_assets.ps1' -Version FluffyHair
# Latest redesigned hairstyle with spring physics:
& './tools/restore_student_var_assets.ps1' -Version VolumePhysics
# Latest supplied preset, preserving volume/spring geometry:
& './tools/restore_student_var_assets.ps1' -Version Preset3704
```

Restoration checks archive hashes and destination paths before writing, refuses unrecognized newer edits, and retains newer unreferenced files. Checkpoints are local and must be copied separately when moving the project. Original actor/stage checksums remain in `../scene03_custom/rollback/pre_rig/`. The earlier `tools/rollback_custom_student.ps1` handles only the shared shader's optional cosmetics extension; it is separate from these character checkpoints.

## Remaining art work

Dialogue now uses four small native blend shapes (Talk, Smile, Curious, Concern), independently of the original 25 skeletal clips plus four appended recovery clips. The runtime crossfades expressions using portrait-expression keys and opens/closes the current 3D speaker's mouth through a readable speech beat (at least 2.2 seconds for short lines; skipping stops it immediately). It is procedural motion without voice/phoneme matching; VN portraits remain still sprites. Brow/lip shapes are an initial pass for manual art review.

Current fit revision 6 uses warm **brown** irises (`appearance_profile.json`, `6b4028`), a closer smoothly curved fringe and the source blouse with welded seams. The added flattened front panel and inner lining are removed; the source garment positions and existing body profile are retained. The custom definition uses a 10 mm arm-clearance margin / 0.80 torso envelope; other character definitions retain their settings. Offline build scripts reproduce these changes; existing humanoid rest bones and all original 25 authored clips remain compatible; the library also contains four new Scene 03 recovery clips. The separate VN sprites already use brown eyes and are unchanged.

Before-fit files are retained locally with hashes. Close Godot, run `./tools/restore_student_fit.ps1 -VerifyOnly`, then omit `-VerifyOnly` to restore the nine scoped source/runtime files. Reimport/restart afterward. Unknown later edits cause a refusal; new unreferenced helper/profile files are retained. This backup is local and is not included in Git or Pages.

Weights are an automatic first pass; finite bone/skin tests do not prove every pose is intersection-free. Fingers remain rigid to wrists. Hair has the spring-chain physics described above; cloth physics, voice-based lipsync and prop/foot IK remain absent; the basic procedural facial shapes above are available. The 43 saved full-preset morph settings are preserved as data, not reapplied over the already shaped OBJ. VaM built-in iris/lash textures and exact SSS/strand rendering are not fully converted. Current Windows face base/makeup imports are lossless 4K, while other maps are capped at 2K; this is not a validated ten-character performance budget.

Package metadata declares Nanako textures/groom **CC BY-NC-SA**, and imported wardrobe/eye packages **CC BY**. Exact attribution is in the provenance manifest. Commercial distribution clearance is not claimed. No paid assets or new dependencies were installed.

Latest local checkpoint: `./tools/restore_student_fit.ps1 -Version DialogueCleanup -VerifyOnly` verifies the 23 scoped art/runtime files saved before this pass; omit `-VerifyOnly` to restore. It includes the prior garment, facial driver, stage, dialogue settings, definitions and animation libraries. The older BeforeFit checkpoint remains separate. New tests/tools/docs are retained and may describe newer behavior after a rollback.

After restoring native source/runtime files, reimport and restart Godot. Re-export the Web build separately if testing the rollback through the local browser server.

## Friendly face and seated fall follow-up

The custom definition sets `rest_smile = 0.5` for a gentle closed-mouth resting smile; greeting weight reaches 0.775. The independent Smile target now raises lip corners and cheeks (maximum component displacement about 4.01 mm). Concern/mysterious expressions soften the smile; mouth movement remains a separate current-speaker channel. No portrait sprite or makeup texture is replaced.

The 31-clip bank includes FallSeated (1.05 s) and SeatedGetUp (2.45 s), with offline bounded leg placement. The heroine lands seated with close knees, braces with her arms and stands at her recovery cue. New local rollback: `./tools/restore_student_fit.ps1 -Version HeroineFall -VerifyOnly`; omit `-VerifyOnly` to restore the 19 scoped pre-pass art/runtime files. Reimport/restart and re-export Web afterward. New tests/tools/docs remain.
