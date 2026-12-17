# Supplied character animations

The original **150 FBX files** in `source/` and five later door FBX files are preserved user-supplied copies. The **124-file school-life batch**, including both briefcase additions, is in `source/school_life/` (257.2 MiB), with hashes/takes/bones/root ranges/status in `school_life_clips.json`. [CASE_INDEX.md](CASE_INDEX.md) lists that batch's cases. Fourteen sources drive Scene 03. Native import and finite samples do not imply complete visual review of every clip.

## School door animation

`source/doors/` holds **Opening Door Inwards**, **Open Door Outwards**, **Opening**, **Opening (1)** and **Opening (2)**. Godot imported the `mixamo_com` take for each. The inwards source supplies the 2.35–3.42 second reach/push excerpt used at the playable school thresholds. The other four clips are archived for future cases. To regenerate `school_door_action.res`, run `tools/bake_school_door_action.gd` after importing the FBX originals. The separate library contains a 1.07-second clip retargeted to the male player. The school door controls leaf timing, and the host owns the player's destination.

Each source includes a static `Take 001` and the actual `mixamo_com` motion. The offline baker explicitly selects `mixamo_com`, maps 52 Mixamo humanoid joints onto the VRM humanoid map (including hands/fingers), and samples at 30 Hz. Global rest-relative rotations are solved back into each target's local bone frames. Target bone lengths and rest offsets remain intact. Hips Y is scaled by rest-height ratio; X/Z travel is removed so animations cannot move the physics root. Other bones and hair retain their hierarchy.

| Source FBX | Baked clip | Length | Current use |
| --- | --- | --- | --- |
| Female Walk | FemaleWalk | 1.167 s | Female definition's walk state |
| Standard Walk | StandardWalk | 1.167 s | Male player's walk state |
| Female Start Walking | WalkStart | 1.867 s | Available, not automatically selected |
| Female Stop Walking | WalkStop | 1.533 s | Available, not automatically selected |
| Female Stop And Start Walking | WalkStopAndStart | 3.733 s | Available, not automatically selected |
| Walk With Briefcase | WalkBriefcase | 1.033 s | Available; no briefcase equipment mode |
| Crouched Walking | WalkCrouched | 1.033 s | Available alternate; current crouch walk selects Sneak |
| Female-Idle | FemaleIdle | 16.633 s | Female NPC's looping idle state |
| Breathing Idle | BreathingIdle | 9.933 s | Male player's looping idle state |
| Running | Running | 0.833 s | Both definitions' looping run state; Shift to run |
| Jump-Idle | JumpIdle | 0.667 s baked | Standing/walking jump; source excerpt 0.48–1.14 s from 1.9 s take |
| Jump-Run | JumpRun | 0.667 s baked | Sprinting jump; source excerpt 0–0.667 s from 1.0 s take |
| Crouching Idle | CrouchIdle | 2.500 s | Looping crouch idle; C toggle |
| Sneaking Forward | Sneak | 1.667 s | Looping crouched movement at 1.6 m/s |
| Talking | TalkMale | 5.933 s | Male player during conversation |
| Talking (2) | TalkFemale | 3.933 s | Female NPC during conversation |
| school_life/Stumble Backwards | BumpBack | 1.200 s baked | Readable upright contact; source 0.12–0.72 s |
| school_life/Picking Up | Pickup | 4.700 s baked | Natural-duration pickup; source 0.5–5.2 s |
| school_life/Carrying | CarryBooks | 10.000 s | Scene 03 standing book hold after gathering |
| school_life/Look Around | LookAround | 4.467 s | Establishing/context reactions |
| school_life/Shoulder Rubbing | RubShoulder | 5.833 s | Post-contact reaction |
| school_life/Acknowledging | Acknowledge | 1.933 s | Apology/receipt nod |
| school_life/Dismissing Gesture | Dismiss | 2.233 s | Irritated/farewell response |
| school_life/Kneeling Down | KneelDown | 2.767 s | Gather books; reverse playback stands up |
| school_life/Reaching Out | ReachOut | 4.000 s | Unanswered call |

The two runtime libraries now contain **25 clips each**, attached as `authored/`, with 52 bone rotations and one in-place hips track per clip. Nine local event mappings supplement the unchanged nine replicated locomotion/dialogue states. `play_action` accepts an explicit nonzero finite speed and optional from-end playback; reverse kneeling is tested. Returning to normal state clears the action. The 60-second sequence uses holds/acting and natural clip timing; it does not globally slow the game.

## School-life batch and scripted cases

`batches/school_life_2026_12_15.txt` is the exact 124-file receipt list. `tools/catalog_animation_batch.gd` verifies checksums, loads every native scene/motion take, samples all bone poses at 31 times and regenerates the manifest/case index. Suggested categories cover school/desk/phone activities, posture/seating/sleep, farming, carrying, briefcase, dialogue/emotion, movement/recovery, exercise, water, vehicle and paired social/assistance. These categories reserve assets; they do not add those systems.

`Walk With Briefcase (1)` (1.033 s) and `Standing W_Briefcase Idle` (14.333 s) are catalogued as a future equipped idle/walk pair. They remain archived until a briefcase prop/equipment context exists. Similar names/suffixes are preserved as separate originals, without assuming they are interchangeable actors or duplicate takes.

The event map covers contact, pickup, carrying, looking, shoulder rubbing, acknowledging, dismissing, kneeling and reaching. CarryBooks loops; other event clips are one-shots. Stumble's falling tail is excluded. Picking Up Object remains reserved for a higher target; the lower Picking Up excerpt is used for the pearl. Exact hand/prop alignment still needs IK. Source timing and all archived files remain unchanged.

Run the catalog after native import:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/school-life-catalog.log --script tools/catalog_animation_batch.gd
```

## Archived for later

These ten latest files retain their native imports and full source motion, but are not baked into runtime libraries or bound to controls:

| Source FBX | Motion-take length | Reserved context |
| --- | --- | --- |
| Talking (1) | 4.800 s | Alternate conversation gesture |
| Talking (3) | 5.167 s | Alternate conversation gesture |
| Talking (4) | 10.267 s | Alternate conversation gesture |
| Talking (5) | 5.000 s | Seated conversation; inspection found hips lower / knees bent about 93° |
| Walking While Texting | 4.000 s | Phone activity |
| Happy Walk | 1.100 s | Mood-specific walking |
| Tripping | 2.767 s | Stumble action |
| Cheering While Sitting | 4.333 s | Seated reaction |
| Left Turn W_ Briefcase | 1.133 s | Briefcase turning |
| Sitting Talking | 44.067 s | Seated conversation |

No chair alignment, phone/briefcase props, stumble rules or activity controller is implemented. To activate a source later, add it to the baker's CLIPS map, choose its looping policy, rebake, and map an appropriate presentation state after its gameplay context exists.

## Crouch, jumps and talking

C toggles crouch while the world has mouse capture. Host physics applies slow movement, disables sprint/jump and shortens a private capsule to 1.45 m (covers the taller sneak pose). A full-height shape query prevents standing into a ceiling. The local camera smoothly lowers; snapshots carry the authoritative crouch bit. Standing/walking jumps select JumpIdle, sprint plus movement selects JumpRun, and the variant remains fixed in flight.

The two jump FBXs contain vertical root travel. The baker takes airborne excerpts, removes all hips translation relative to the target rest position for these clips, and resamples rotations to the nominal flight `2 * 6 / 18 = 0.667 s`. CharacterBody3D alone controls height and gravity; there is no second animated vertical leap. Source files remain intact. These responsive jump poses do not include the full source's anticipation or landing sequence, and cannot adapt perfectly to every elevated landing/ceiling hit without future landing states/IK.

Male Talking and female Talking (2) are independent configurable selections, rather than gender labels inferred from filenames. Only the current entry's speaker plays a talk loop while its text reveals; the listener uses authored Idle. Completed/skipped text, choices and fades use both idles. `CharacterPresentation.conversation_blend_time` defaults to 0.24 s and `conversation_turn_speed` to 8.0. Visual yaw turns toward the counterpart without moving the physics root or camera. A reliable host-approved speaker-role cue replaces the previous aggregate NPC talk boolean, including late join. Each concurrent local reader retains their own NPC facing/speaking view; observers use the lowest active reader ID. No bone transforms, animation time, text/choices or line indices replicate. No lipsync, voice timing, foot-turn clip or gaze IK is implemented.

## Arm clearance

`src/character/arm_clearance.gd` is a bounded SkeletonModifier3D that runs after animation playback/crossfades. It samples upper-arm, elbow, forearm and wrist positions against an approximate torso envelope, then applies the minimum outward upper-arm rotation found at one-degree increments (maximum 30 degrees). The forearm/hand inherit the rotation, preserving their authored bend. Hands sufficiently in front of the torso are left alone, so gestures are not forced into a fixed A-pose. Original clips, bone lengths, root transforms, physics and networking are untouched.

Both VRM definitions enable it. Tune `arm_clearance_margin`, `arm_radius` and `torso_width_ratio` on CharacterDefinition for different body/clothing widths (values are in unscaled skeleton meters). Defaults remain disabled for generic non-humanoid fixtures. The component uses the VRM humanoid map rather than hardcoding VRoid bone names.

This is visual overlap reduction, not exact mesh/cloth collision or full-body IK. Extreme poses or replacement outfits can still need custom settings, weights or authored animation fixes. All nine states plus nine event actions are sampled at 61 times per rig (2,196 poses) in `tests/arm_clearance_tests.gd`; native modifier processing is also checked. Scripted action selection/reverse playback and in-scene acting are tested separately.

Rebuild after an editor import if sources or avatar rest rigs change:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/walk-bake.log --script tools/bake_walk_animations.gd
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/walk-test.log --script tests/walk_animation_tests.gd
```

The retargeter is tailored to the supplied Mixamo-named rigs and VRM 1 humanoid maps, not arbitrary skeletons. It preserves authored timing except for explicit jump/contact/pickup excerpts. Standing walk/run speeds remain 4/7 m/s, crouch is 1.6 m/s. Foot sliding and transition differences remain until gait calibration and foot IK. Start/stop clips are retained rather than forcing long transitions into responsive movement. Motion tests verify source takes, finite bone-only tracks, fixed jump hips, action/loop selection and state restoration; physics tests cover stance/jump restrictions. All peers use the same project assets. The school-life archive does not change the network protocol.

## Scene 03 fall and recovery follow-up

Each actor library retains its original 25 clips and appends four one-shot clips via `tools/bake_scene03_recovery.gd`: FallForward from Tripping (1), source 0.70–2.10 s (1.40 s runtime); GetUp from Standing Up, source 2.50–9.50 s (7.00 s runtime); LookBehind (4.03 s); ShakeHead (1.80 s). Both base humanoid libraries and the independent student library contain 29 clips. Run this append tool after rebuilding the base libraries. Existing locomotion/talking clips are retained rather than rebaked. Hip Y is preserved for a true floor transition, with horizontal root travel still removed.

The Scene 03 protagonist falls; the heroine stumbles and kneels to check on him. Natural-length recovery precedes shoulder-rub, looking-behind and head-shake reactions. Staged AnimationPlayers use the same bounded manual clock as the routes so a loading/background hitch cannot fast-forward only the pose. No physics-root motion or network animation stream is added.

## Seated heroine fall

Two more one-shot excerpts bring each library to 31 clips: FallSeated uses Stumble Backwards 0.45–1.50 s (1.05 s); SeatedGetUp uses Situp To Idle 0.45–2.90 s (2.45 s). Offline `seated_fall_pose.gd` uses bounded iterative leg rotations to keep low seated knees near 12–13 cm separation, preserve bone lengths/foot orientation and prevent new ankle sinking. It only edits these baked excerpts; the 25 original motions and four previous recovery clips are retained. The heroine stops in a supported seated landing instead of continuing the source backward roll, then stands from the matching seated take.
