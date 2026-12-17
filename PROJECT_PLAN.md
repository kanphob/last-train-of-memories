# Project plan

## Debug entry points, NPC sandbox and doorway polish — 2026-12-17

Debug opens **Scene Start**, **Sandbox (Freewalk)**, **VN Scene Test**, **Character Lab** and **Map Lab**. Scene Start runs the full opening. VN Scene Test opens Scene 03 at its conversation and returns to the menu after review. Sandbox starts as an offline game with three preview actors. Use its tools to place actors, start room waypoint routes and play or hold the existing pose presets.

School doors now align the player before opening and use the existing physics motor to walk across the threshold. The player walks out of the destination after a short local fade. The authored grip and hand IK play only when opening a closed single leaf. Double leaves open during the approach and use the normal walk. See [door traversal and Sandbox controls](scenes/world/README.md).

## Playable school interiors — 2026-12-17

The six local DragonPhantom interiors now connect to both Windows gameplay modes. The exterior door leads to the lobby, and the lobby connects to the school hallway and four signed room doors. Walk up to a threshold to play the supplied inwards opening beat, then continue into the room. Every destination has an exit, a solid floor, and authored wall collision. The ENet host controls crossing and sends each player's current room to late joiners. See [school traversal and setup](scenes/world/README.md#playable-school-interiors).

## AddonPackages review and environment art — 2026-12-17

Windows Debug now has an Asset Library with the complete 374-package local catalog, on-demand source image previews and six converted DragonPhantom school interiors. ZRSX supplies 264 local image maps and nine material sources applied to the playable Debug courtyard. Character Lab has local swaps for thirteen hair designs, three AT5 lash sets and a blouse/skirt/socks set on both named characters. Python conversion tools and all converted source packs remain local. Further work includes interactive furniture, clothing deformation polish and conversion of additional source types.

## Current blouse and groom polish — 2026-12-16

Mengmeng's original short-sleeved blouse has a small bounded lift on its lower front surface and a slightly rounder chest fit. The source mesh/UVs and covered garment layers remain; no new front panel is introduced. Nanako's fringe is preserved while side, ponytail and nape source-guide layers are fuller, closing the visible rear split. Both named models and Godot wrappers were rebuilt. Character Lab, rig, hair-motion, Main/Debug mode and Web art tests passed locally. The browser pack remains below its existing size gate. Extreme poses and hair/cloth collisions still need manual art review; no push/deployment was performed.

## Current art fit and face priority — 2026-12-16

Mengmeng's school outfit/body and hips have a narrower, continuous fit; the waist seam is closed with a body-derived white shirt layer. Her converted pink groom has denser, finer locks with the same spring-chain motion. Nanako retains her established look with subtle strand shading. Both have the source preset's two covered undergarment meshes. All four active character definitions now relax hanging upper arms inward within the existing torso clearance check; animation clips and networking remain unchanged. Windows uses source 4K lossless face base/makeup for both named characters. The browser profile uses 2K face base/makeup, smaller secondary facial/wardrobe maps, active-map filtering and one shared copy of identical underlayer textures. The Web pack remains below the existing 100 MiB gate. Hair/cloth weighting still needs artist polish; no ten-character art performance claim is made.

## Current authorized follow-up — Character Lab and named VAR characters

Implemented a four-character local Lab with all 150 archived FBX takes plus each model's 36 game-ready entries, search/categories, timeline/frame steps, reverse/speed/loop, expressions, orbit/zoom and hair review. The new OBJ body is a separate rig. Nanako now uses the explicitly selected Nanako VAR; Mengmeng uses the supplied appearance and Mengmeng VAR with matching visible school clothes. Named definitions/wrappers preserve stable IDs and Debug's existing casting. Main/ENet authority, story logic and production cast remain unchanged. See [Character Lab](CHARACTER_LAB.md) and [executed checks](tests/TEST_RESULTS.md). Manual deformation/strand polish and a dedicated Mengmeng story/portrait remain content work.

## Current art and conversation polish — 2026-12-16

Latest Scene 03 pass now makes both characters fall: the protagonist trips forward, while the heroine falls backward into a supported seated pose with close knees. She holds the landing, then uses a matching seated-to-standing excerpt. Six appended one-shots bring each library to 31 clips while retaining the original 25. The 30 + 30 second acting phases, timed choices and smaller drop-only pearl remain. The custom heroine now has a configurable friendly resting smile, lifted lip corners/cheeks and brighter greetings, with softer concern expressions.

Latest local follow-up removes the added blouse front/lining, gives short lines a readable minimum speaking beat, and makes the custom lip target clearer. Scene 03 no longer attaches the pearl to the heroine: it appears only at the drop cue, at 30% of its former physical size, and retains the original pickup/reward sequence. No push is scheduled for this polish pass.

Publishing cadence: accumulate and validate local progress, then push at substantial milestones. The user requested stopping frequent pushes; the pending upload was cancelled and the remote remains at `989f9bb`. The Main/Debug and current art/facial work is local until the next substantial publishing milestone.

Follow-up: conversation close shots now use a 1.70 m distance / 30° FOV and head/shoulder framing. Custom facial shapes and existing VRM targets add smooth dialogue-key expressions and subtle current-speaker-only mouth motion. Portraits remain separate images; no animated 2D lipsync is claimed.

Speaker changes now drive a smooth local close shot for both ordinary E conversations and Scene 03; choices/narration return to the two-shot and closing restores the gameplay camera. Debug casts the independent student in the courtyard and plot. Her warm brown irises, forehead-fitted bangs, less splayed arm-clearance envelope and original blouse without an added front panel are reproducible offline art settings. Body width/depth, humanoid rest bones and the 25 authored clips remain unchanged by this polish. Detailed VN portraits stay separate.

The current art is a prototype: automatic garment weights, coarse hair lobes, approximate spring colliders and no cloth/facial simulation still need manual art polish. This phase does not add farming, schedules, housing, persistent saves or browser multiplayer. See `tests/TEST_RESULTS.md` for verified scope and `tools/restore_student_fit.ps1` for the local guarded art rollback.

## Latest authorized follow-up — Main and Debug modes

The menu now defaults to **Main**, which exposes courtyard exploration, ordinary interaction and native host/join. **Debug** groups the in-progress Scene 03 story, custom student courtyard, portrait preview, character animation/hair lab, diagnostics and experimental inventory. Planned farming/school/housing are labeled as unimplemented rather than offering fake gameplay controls.

In Debug, `custom_student_01` appears as the actual 3D classmate and Scene 03 heroine, using the existing rig/actions/spring hair and her black-haired portrait expressions. Main retains the original female VRM and unchanged male protagonist. The host selects the mode; reliable initial-world synchronization applies it to clients and late joiners before spawning the cast. Mode changes require leaving the session.

Added focused mode/identity/cleanup tests, full new-cast Scene 03 timing/reward coverage and two three-process ENet mode runs. Web includes both modes and the new 3D character, using an export-only texture budget while keeping native/source art unchanged. See the latest `tests/TEST_RESULTS.md` and `WEB_DEPLOYMENT.md`.

## Latest authorized follow-up — GitHub and browser build (2026-12-16)

Connected the existing local project to `kanphob/last-train-of-memories` while retaining its initial main commit. Added Git LFS for the independent custom character's large GLB/normal maps; raw source archives, tools, build output and local rollback checkpoints stay outside Git.

Implemented the real Godot browser export with Compatibility/WebGL 2, GodotPhysics3D, explicit no-thread templates and a bundled OFL Thai font. Solo uses OfflineMultiplayerPeer and the same host gameplay rules, while native Windows retains Forward+/Jolt/ENet host/join. Web offers courtyard, opening story and a portrait conversation preview. Lossless VRM scene compression reduces the browser payload substantially without changing model/animation data. A small scene component reduces lighting energy for Compatibility rendering.

Added a SHA256-verified official template/editor bootstrap, artifact checks and a GitHub Actions Pages build/deploy workflow. Pages activation/authentication and the actual deployment result must be verified separately; creating workflow files alone is not a published playable site. `WEB_DEPLOYMENT.md` documents scope, setup and browser limits; `THIRD_PARTY_ASSETS.md` records credits and the owner's redistribution permission confirmation.

## Latest authorized follow-up — VN portrait poses (2026-12-16)

Generated three independent transparent sprites for Custom Student 01 from the user's two pose collages and the existing neutral artwork: greeting, curious and mysterious. Bound these to the three NPC lines in the local review conversation. Added optional per-line pose keys, legacy portrait fallback and a 0.2-second image fade. Player replies, narration and choices retain plain text with no portrait. The old neutral and original heroine art remain preserved.

Added `scenes/characters/custom_student_dialogue.tscn`, a runnable F6 review over the existing live courtyard/morning lighting. The studio E preview also uses the variants. This finishes the requested art/scene test; it does not assign the independent character to main gameplay. Source/animation/network state is unchanged. See `assets/characters/custom_student/portraits/GENERATION.md` for saved prompts and `tests/TEST_RESULTS.md` for the fresh rendered/network checks.

## Phase 1 — playable network foundation

Implemented: Godot 4.8 Forward+ project, menu, solo/host and direct-IP join, ENet 1–10-player sessions, courtyard collision blockout, third-person walk/run/jump, smooth camera orbit/zoom with spring-arm collision, authoritative spawn/despawn and movement, late-join roster, reconnect through menu, interaction probe with server validation, and debug connection/roster/motion/snapshot display.

Art uses replaceable capsules and environment boxes only. No gameplay systems from later phases are included.

Acceptance: import and run without script errors; two instances see each other's host-simulated movement; late joining and rejoining produce correct rosters; ten participants coexist; an eleventh cannot join; clients cannot submit arbitrary transforms; notice responses pass host checks.

## Phase 2 — Character and Art Foundation (current)

The user's revised Phase 2 replaces the former persistence scope. Implemented an extensible humanoid presentation scene, CharacterDefinition Resources, imported GLB/skeleton/animation support, idle/walk/run/jump/interaction playback with crossfades, soft toon shader and skin/hair/clothing presets, and separate portrait expression references. Reuses the authoritative controller, camera, interaction validation and ENet snapshots. Interaction animation starts only after host acceptance.

The supplied male VRM is the player and the female VRM is the currently animated NPC/heroine. Each rig has 25 baked clips, with nine Scene 03 actions alongside unchanged movement/dialogue states. Nine of the latest 124 sources are active; 115 await a context. Arm clearance reduces overlap. Exact hand/foot contact, final gait/secondary motion and full MToon remain unfinished. A new independent OBJ-based character now has its own rig, hair, clothes/materials and 25 retargeted clips, without replacing the current game actors. See the art/animation guides.

## Authorized follow-up — crouch, jump variants and conversation gestures

Implemented C-toggle crouching and slow sneaking, a private per-player capsule, headroom validation before standing, smooth camera height, and sprint/jump restrictions while crouched. Host physics selects the standing or running jump at takeoff and retains that variant in flight. Airborne poses are sampled from supplied jump clips with vertical root travel removed, keeping gravity authoritative. Reliable conversation participation/speaker cues preserve independent local readers and late join. No dialogue progress, portraits or bone transforms are replicated. No sitting/texting/tripping gameplay or other simulation systems were added.

## Authorized follow-up — conversation facing and speaker turns

Both actors smoothly face each other using only visual yaw. Explicit NPC/PLAYER roles drive Talking for the current speaker and authored Idle for the listener, with 0.24 s crossfades; text completion/skip, choices and fades idle both. Each choice now shows the player's spoken answer before returning to the NPC branch. Host locks remain active while listening. Concurrent readers retain their own NPC counterpart; observers use the lowest peer ID as focus. Close/disconnect clears poses and restores the NPC's original facing. Actual skeletal blend continuity, both branches and three-process speaker/facing synchronization are tested. Voice/lipsync/gaze IK and foot-turn animations remain future polish.

## Authorized follow-up — Scene 03 and the phoenix pearl

Implemented the 08:27 accidental meeting as a local staged opening: running male, female with books emerging from a corner, collision/scatter/white flash, fifteen-entry VN with four mysterious branches, unknown name `???`, hurried run into school, dropped red glass pearl with internal phoenix mark, protagonist's unanswered call and pickup. Menu/Join/HUD launch paths, cancellation and original camera/actor restoration are included. The existing portrait and speaker-specific talk/idle remain in use.

The user's requested reward adds a deliberately small inventory slice: data-driven ItemDefinition, fixed host-granted pearl, per-run phase/token/branch checks, one-time entitlement, owner-only reliable snapshots and I-to-inspect UI. This does not complete the planned persistence/inventory foundation: story completion and items are connection-scoped, with no saves/authenticated identity/general transactions. Cinematic actors do not replace the shared stationary NPC preview or add NPC schedules. See `scenes/story/README.md` for timeline, boundaries and remaining animation polish.

## Authorized follow-up — school-life animation archive

Preserved all 124 newly supplied FBXs, including both briefcase additions, with checksums, native take/skeleton metadata, finite pose samples and a generated case index. Use three retargeted actions in Scene 03: a short Stumble Backwards contact excerpt, Picking Up for the pearl, and Carrying for a stationary book hold after gathering. Scripted actions are separate from replicated movement states and yield back to normal conversation/locomotion. Remaining school/prop/posture/farming/action/water/paired clips stay archived until their context exists. No additional gameplay modes, romance/combat/sports or NPC activity simulation are implemented by this archive.

## Authorized follow-up — one-minute acting and custom heroine prototype

Scene 03 now has 30 real-time seconds before VN and 30 after it, excluding reading/choices. Editable marker routes bring the running heroine around the wall corner into the running protagonist's path. More readable contact/reaction/apology/gather/call/pickup/inspection beats use six additional authored actions, reverse kneeling and a natural-duration pickup. CinematicCamera frames both actors, and a compact portrait leaves their heads/chests visible. A shared Pacing Resource drives presentation and host phase guards. Existing controls, ordinary E dialogue and one-time inventory entitlement remain intact.

The user selected their OBJ as the future Scene 03 heroine, then confirmed only OBJ is available and requested a rigging prototype first. Both meshes and MTL originals are archived, base skin materials are prepared, and a static GLB/scene/head preview is exported/tested. There are no bones, skin weights, hair, school clothing or animations in these inputs. The current animated VRM remains active until rigging/retargeting and an identity/wardrobe review are complete. See `assets/characters/scene03_custom/README.md`.

## Authorized follow-up — independent custom student

The latest user direction is to create a **new character rather than replace/merge the existing heroine**, using the four supplied OBJ/MTL files and the black-fringe/side-ponytail, white-blouse, plaid-ribbon and navy-skirt look. Implemented `custom_student_01` as an isolated CharacterDefinition/GLB/runtime scene and F6 animation-review scene. The armature is newly authored (54 Student_* bones); body weights are anatomical, normalized and transferred barycentrically to clothes. New hair geometry uses the source groom/scalp and an authored calm ponytail. No VRM body, skeleton or hair is used in the final asset.

The four OBJ/MTL files supply body/face geometry and material aliases, not clothing/hair meshes or image pixels. Matching face diffuse/makeup, four outer garments and guide data are recovered from the same local VaM preset/packages as requested, with exact source hashes and license metadata. All 25 existing user motion takes are baked separately for this skeleton. The current Scene 03, VRM definitions/libraries and original sources remain unchanged; rollback snapshots/hash checks and a guarded shared-shader rollback are supplied. Detailed VN art remains separate and is not reassigned to this new identity.

The result is a tested first rig/art pass, not final manual weight painting or a pixel-identical VaM render. Hands remain rigid at the wrist; facial animation, exact eye/lash materials, cloth/hair dynamics and extreme-pose intersection polish remain future art work. Nanako package metadata declares CC BY-NC-SA; commercial asset clearance is not claimed. See `assets/characters/custom_student/README.md` and the latest tests.

## Authorized follow-up — full-preset materials and slender student fit

Integrated full preset `1797305609.json` into the independent character. Nine visible VAR parts include stockings and four eye overlays alongside the four outer garments. Source normals/specular/gloss, makeup, colors, transparency and groom colors use isolated character shaders and a decoded material profile. Combined-material aliases are resolved explicitly. Runtime textures stay at 2K. Saved morph/expression settings remain data; VaM physics/plugins and exact skin/strand rendering are not ported.

The user confirmed a student context with nonsexual proportions, then requested a slimmer silhouette. A smooth rest-space fit reduces torso/leg width up to 4% and depth up to 8%, fitting body and wardrobe together while preserving head/face/height/joints. The same 25 clips remain usable. Local checkpoints preserve the earlier character, full-preset version before slimming, and validated current pack. Existing actors and Scene 03 are unchanged.

## Authorized follow-up — side hair and ear correction

Corrected an independent-character hair-cap bug: a coordinate-only mask copied 748 ear polygons into black hair. Cap geometry now uses Face/Head scalp surfaces only, with a clipped continuous hairline. Root fitting targets actual scalp; duplicate temple/nape/ponytail grooms are removed, temple locks sit in front of ears, and a closed tapered tail anchors to the scalp. Softer highlights reduce the plastic appearance. A profile render regression compares ear pixels against a hair-hidden skin reference. The pre-fix Current checkpoint is preserved alongside HeadFix. Rig, body proportions, wardrobe, portrait, gameplay actors and network code are unchanged by this correction.

Revision 3 restores fuller temple/rear-ear coverage after the user's review identified excessive trimming in revision 2. Additional face-framing and rear-ear locks connect with a lower side hairline while ear polygons remain excluded. Profile tests now check that side hair is present as well as that ears retain skin color. SideHair and the previous HeadFix are separate local checkpoints; other character/gameplay systems are unchanged.

Revision 4 adds 80 short, tapered loose clumps around the rear head/crown/nape and outer ponytail, per the user's request for a softer, cuter hairstyle. A separate offline helper and skinned hair component reuse the same head bone/colors. Side/ear coverage checks remain, and a rear render A/B toggles only the new clumps. FluffyHair preserves this version alongside the prior SideHair snapshot. Hair physics and final artist grooming remain outside this pass.

## Authorized follow-up — complete volumetric hairstyle and spring motion

Revision 5 replaces the previous hairstyle with newly authored volume: scalp shell/ear openings, layered fringe/side locks, gathered back and a four-lobe side ponytail. It retains the same black fringe/side-tail identity. The original 54 humanoid mappings and 25 clips are preserved; 43 dedicated hair joints/end markers form 11 spring chains. Typed local SkeletonModifier3D/Verlet code provides inertia, damping, gravity, bend/length limits, approximate head/ear/neck/chest collisions, 120 Hz fixed steps and teleport/hitch resets. A Resource exposes tuning. It is cosmetic and per instance, without new RPCs or authority changes.

P/F controls in the independent art preview provide a looping walk/run/jump/turn/stop route and simulation on/off. The original game actors and Scene 03 remain unchanged. VolumePhysics preserves the current design; FluffyHair keeps the prior rigid version. Exact strand/mesh/self-collision, wind and cloth simulation are not implemented. See the character guide and executed tests.

## Authorized follow-up — latest supplied source preset

Applied `1797353704.json` as the custom character's configured source. All 120 direct package targets were found/hash-checked. Its 11 clothing references, 10 hair references, textures and material options match `1797305609.json`; differences are saved pose/simulation/wind and transient morph state. Existing visible wardrobe/skin/makeup/material assets are extracted/provenanced from the new preset. GLB, editable Blend, 25-clip library, spring profile and portrait bytes remain unchanged; runtime material/source metadata is regenerated. Native volume/spring hair stays active. Source-preset selection is now data-driven, with an equivalent-assets audit/no-rebake path, Preset3704 checkpoint and prior VolumePhysics rollback. No new body morphs, VaM plugins or saved physics state are applied.

## Authorized follow-up — new portrait and speaker presentation

Generated a separate transparent VN portrait for the black-haired custom student from the user's latest reference. Its definition and F6/E art-review conversation use the new sprite; the existing heroine portrait/identity stay separate. Shared DialogueView now uses VN portrait/location/dimming only for NPC lines. Player/narration lines and revealed choices use ordinary screen text over the live world. Mode fades are local and leave conversation control locks/speaker animation routing intact. Tests cover role changes, fallbacks and viewport bounds.

## Authorized follow-up — future environment asset library

Copied and SHA256-verified all **114 supplied VAR packages (5.07 GiB)** into a local source library outside Git. A catalog retains provenance, declared licenses, dependencies and payload types: 82 Unity asset bundles, 23 plugin/tool packages and nine preset/texture/data packages. Nothing is enabled in gameplay or executed. Native conversion awaits a specific scene task; the current courtyard is unchanged. See `assets/library/var/README.md`.

## Authorized follow-up — first local conversation preview

Implemented E-to-talk with host validation, requester-only opening, 0.4-second fade-in / 0.3-second fade-out, portrait/name/textbox, typewriter, choices and local control locking. The Thai scene reveals Seo-eun's name with a memory-related mystery. The detailed portrait and canonical reference remain unchanged. Per the user's selected presentation, the background is now the live gameplay world using the same camera; NPC/other players/sky/foliage continue animating. Local nameplates hide and restore with the overlay. Completion/Escape/disconnect cleanup remain tested. No school simulation, rewards or shared events are introduced. See `assets/dialogue/README.md`.

## Authorized follow-up — stylized school courtyard

Replaced the test-world script with editable modules: school exterior, facade/windows, paved paths, six cherry trees, four benches, six planters, board and gate. The morning sky now has drifting soft clouds, alongside warm sunlight/ambient fill, soft bounded shadows and subtle glow. A small foliage vertex sway supplies the breeze. Native MultiMesh batches handle repetition. Dialogue uses the world live; offline captures remain available for art/static events. This is replaceable placeholder exterior art, without school interiors or weather/day-cycle simulation. Structure, lighting and tests are in `scenes/world/README.md`.

## Next foundation — persistent identities and authoritative transactions

Implement application-level player and world UUIDs, a versioned save schema, safe atomic saves/backups and persistent reconnect mapping. Extend the Scene 03 item catalog/bag into general inventory transactions behind a shared command validation/result boundary. Persist story completion, entitlements and owned items. Validate ownership, quantity, revisions and duplicate requests. Add a versioned initial-state handshake. Test save round trips, corruption recovery, reconnect ownership, duplicate transaction rejection and late-join consistency before adding more gameplay.

## Phase 3 — first farming and calendar slice

One crop, soil preparation, planting, watering, growth and harvest; shared clock, calendar, seasons and ownership. Host-only simulation, resource-driven crop definitions, reliable transactions and save migration. Validate two players acting on one plot concurrently.

## Phase 4 — school town and NPC slice

Modular school/town scenes, NPC identity Resources, navigation and daily schedules, timetable, attendance, one subject/skill and one club. Start with a small NPC cast and persist their states. Profile host navigation and replication.

## Phase 5 — relationships and visual novel presentation

Local dialogue UI with separate backgrounds and transparent expression portraits, character positions, names, branching choices, fade/optional voice hooks and host-validated relationship effects. Define explicit shared-event rules. Maintain portrait/gameplay identity references.

## Phase 6 — housing and economy

Grid build preview/rotation, modular floors/walls/doors/windows/roofs, collision validation, furnishings, property permissions, shops and crafting. Host validates placement and money/item transactions. Test competing edits and private/shared property access.

## Phase 7 — content and production readiness

Replace blockout art with consistently styled GLB assets and Korean-inspired natural-proportion characters. Add rigged locomotion, customization, stylized materials and scalable graphics options. Improve network latency handling, security, join UX and profiling; test real Windows machines and WAN conditions. Expand school events, dialogue, seasons and exploration only after the vertical slice is stable.

## Validation record

Environment: Windows, Godot **4.8.stable.official.6b1d9928d**, Forward+ D3D12 on NVIDIA RTX 4060. See `tests/TEST_RESULTS.md` for executed checks and limitations. No paid assets or external libraries were introduced. Git version control is used for local checkpoints; publication is a separate step.
