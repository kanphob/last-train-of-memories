# Last Train of Memories

## Current Character Lab

Choose **Debug → Character Lab** to switch the male, original female, **Nanako** and **Mengmeng**, and preview **150 archived motions + 36 game-ready clips** per model. Search/filter, play/pause, scrub/step, reverse, adjust speed/loop, orbit/zoom and test hair physics. Nanako uses the selected Nanako VAR and remains Debug's heroine; Mengmeng has her own pink twin-tail look and supplied short-sleeved school outfit. Open [CHARACTER_LAB.md](CHARACTER_LAB.md) for named asset paths, rebuilding, controls and limits. This local update is not automatically pushed to the public site.

The current art fit adds denser pink hair, a slimmer Mengmeng body/hip under her uniform, and the preset's covered undergarment layers to both named characters. Her blouse front now sits slightly higher. Nanako keeps her fringe with fuller side, ponytail and rear nape hair. Hanging arms sit closer to the torso across all four active avatars. Windows loads each named character's original 4K face and makeup. The Web build gives those two maps priority at 2K.

Godot 4.8 / typed GDScript / Forward+ / Windows. A playable networked courtyard for one host and up to nine clients. The supplied **male VRM is the player**, with retargeted Standard Walk motion. The **female VRM is a stationary classmate NPC**: approach her and press **E** to fade into a local visual novel conversation. No external dependencies or paid assets. See [the character guide](assets/characters/ART_PIPELINE.md), [walking animations](assets/animations/README.md), and [dialogue guide](assets/dialogue/README.md).

The world uses a modular pastel school exterior, soft morning clouds and foliage breeze. See [scene structure/lighting](scenes/world/README.md). Ordinary E dialogue keeps the gameplay camera/world live; Scene 03 uses local cinematic shots and a compact portrait to leave the interacting actors visible.

**New opening:** choose **เริ่มเรื่อง — Scene 03 / New Story** for the 08:27 accidental encounter: running/collision, scattered books, white flash, four mysterious VN choices, her hurried departure and the red phoenix glass pearl. It becomes a host-granted quest item visible with **I**. Joining also starts a private opening after connection. The original courtyard-only host button and E dialogue preview remain available. See [Scene 03's timeline, structure and limits](scenes/story/README.md). Progress/items currently last only for the connection, without save/load.

Scene 03 now has **60 seconds of acting (30 before VN + 30 after)**, plus user-controlled reading/choices. Both characters run on different routes and collide after the wall; contact, looking, shoulder rubbing, gathering, calling, pickup and inspection have readable holds. The [case index](assets/animations/CASE_INDEX.md) tracks the 150-source archive; nine latest sources are active and 115 remain reserved.

The supplied OBJ/MTL also has an [independent new character](assets/characters/custom_student/README.md): 54 humanoid mappings plus dedicated spring-hair joints, black fringe/side-ponytail hair, original makeup/outer clothes, and 25 retargeted motions. Open `scenes/characters/custom_student.tscn` with **F6** (1–8 poses, right-drag orbit, wheel zoom). It does not replace Scene 03 or either VRM character. The earlier [static rigging prototype](assets/characters/scene03_custom/README.md) remains archived. Rollback and source licenses are in the character guide.

The independent character uses the supplied full preset's makeup, PBR maps, stockings and eye overlays, plus a redesigned voluminous black fringe/side ponytail with local spring-chain physics. The 54 humanoid mappings remain, alongside 43 hair joints. In its F6 review scene, **P** toggles looping movement tests, **F** toggles hair physics and **E** previews the separate VN portrait. Body/uniform fit and earlier hairstyles have rollback checkpoints. NPC lines show portraits; player/narration lines and choices use screen text over the live world. The [114 future-use VAR packages](assets/library/var/README.md) remain archived sources.

## Run

1. Import `project.godot` in **Godot 4.8 stable** and run with F6 only on `scenes/main.tscn`, or use F5 from any scene.
2. Click **Play Solo / Host Game**. Playing alone uses the same authoritative server as co-op.
3. Launch another game instance. Enter `127.0.0.1` for a same-PC test, or the host's LAN IP for another PC. Match the port and select **Join Game**.
4. The default port is **UDP 24567**. For Internet play, the host needs an accessible public address and router UDP forwarding. CGNAT may prevent direct hosting. There is no relay, lobby service, UPnP, or invite service.
5. Press Escape to release the pointer, then click **Leave Session**. Rejoin using the menu. Host departure ends the session for everyone.

The locally extracted engine at `.tools/godot/` is ignored by Git and is optional. With another installation, use its executable instead:

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path .
```

## Controls

On a touchscreen browser, use the left stick to move, drag the right side to look and pinch there to zoom. The on-screen buttons cover talking, jumping, running and crouching. Sandbox also has a tap-to-open editor. Keyboard and mouse controls remain available on desktop.

| Input | Action |
| --- | --- |
| WASD | Camera-relative movement |
| Shift | Run |
| Space | Standing/walking jump |
| Shift + WASD + Space | Running jump |
| C | Toggle crouch; WASD sneaks; C again to stand when there is headroom |
| Mouse | Orbit third-person camera |
| Wheel | Smooth zoom, 2–10 m |
| E | Interact with aimed notice, within 3 m |
| I | Open/close the gameplay inventory |
| Escape | Release mouse for UI |
| Left click in world | Capture mouse |

Walk forward toward the female student until **[E] คุยกับนักเรียนหญิง** appears, then press E. The Thai conversation introduces **ซออึน** at their first school meeting, with a memory-related mystery. The detailed reference-based portrait/textbox overlays the live courtyard; NPC animation, other players and breeze continue behind it. Use E/Enter/Space/click to advance and Escape to return. Movement/camera input is blocked while reading; local floating nameplates are hidden and restored on return. The [face/identity base](assets/art_reference/CHARACTER_IDENTITY.md) remains unchanged.

The roofed bulletin board still works by aiming and pressing E. Trees, benches, planters, school exterior and low boundary walls have simple collisions. Idle, walk, run, crouch, standing jump, running jump and talking use supplied FBX motion. Crouching slows movement, disables sprint/jump, shortens each player's collision capsule and lowers the camera smoothly. Standing is blocked under low ceilings. A post-animation modifier reduces arm/torso overlap. Foot IK, gait calibration and secondary hair/skirt physics are future work. The morning breeze affects environment foliage, without physical wind or a weather/day-cycle simulation.

During the live VN conversation both actors smoothly turn to face each other. Only the current speaker uses Talking (male `Talking.fbx`, female `Talking (2).fbx`); the listener uses their authored Idle. Text finishing, choice menus and fades put both actors in Idle. Choosing an answer displays a player-spoken reply before the NPC continues. Gesture transitions crossfade over 0.24 s. Each player reads locally; the host validates participation and relays only a small speaker-role cue. Concurrent readers see their own NPC counterpart; observers use the lowest active peer ID as NPC focus. All 16 newly supplied sources remain preserved in `assets/animations/source/`, with checksums and active/archive status in `additional_clips.json`.

## Automated tests

```powershell
& '.\tests\run_network_tests.ps1'
& '.\tests\run_action_network_tests.ps1'
& '.\tests\run_story_network_tests.ps1'
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/actions.log --script tests/action_tests.gd
# Or supply an installed engine:
& '.\tests\run_network_tests.ps1' -Godot 'C:\path\to\Godot_console.exe'
```

The suite launches real headless Godot processes on localhost (UDP 24671 and 24672), taking roughly 35 seconds. Keep those ports available. Logs are written under `test-results/` (ignored by Git). A nonzero exit or script error fails the suite. The runner stops its own remaining processes on failure.

Tests exercise authoritative movement and jumping, snapshots, late joining, reconnect/despawn, interaction distance and RPC response, invalid input rejection, camera smoothing and zoom limits, ten-player roster convergence, and rejection of the eleventh connection. Test-only startup arguments load `tests/network_probe.gd`; normal play never loads it.

The action network suite uses three real processes on UDP 24681. It checks both jump variants, crouch/stance snapshots, speaker-specific talk/idle, independent facing for concurrent readers, late joining, normal close and disconnect cleanup. `tests/conversation_pose_tests.gd` checks actual skeletal crossfade continuity and smooth yaw. The rendered action suite tests C toggling, camera height, reduced speed, blocked jumping, per-player capsules and low-ceiling clearance. The headless display cannot capture the mouse, so it skips only the four mouse-capture-dependent C checks.

For a manual two-window test, host and join, move both students, toggle C and sneak, stand/jump, then run/jump. Approach the female classmate from different sides and press E in each window. Check both actors face each other, only the current speaker gestures, and a selected answer makes the male speak. Closing one conversation keeps the other view intact. Leave/rejoin and close the host. Use ten game instances for an interactive capacity test if desired; the automated suite already checks ten headless participants.

## Scope and limitations

- No persistence yet: reconnect creates a new peer identity and spawn. `player:<peer_id>` identifiers remain stable only during the connection. Authentication and persistent identity belong to the next persistence foundation phase.
- No client prediction or reconciliation. The local client follows smoothed server snapshots, so Internet latency is noticeable. Jump input currently shares the unreliable movement channel; poor networks can lose an individual press.
- Nine motion states drive local AnimationPlayers from authoritative snapshots. Both VRMs have authored locomotion, jump, crouch and talk mappings. Jump uses airborne excerpts resampled to the nominal physics flight; there are no anticipation/landing sub-states or foot IK. The notice's short interaction gesture remains temporary. Archived sitting/texting/cheering/tripping clips have no gameplay controls yet. Arm clearance uses an approximate envelope rather than full cloth/mesh collision. The importer supports VRM 1.0 and approximates full MToon.
- Talking gestures follow each entry's actor role and typewriter duration, without lipsync, gaze IK or voice acting. Whole-body yaw turns in place, without a foot-turn animation. The detailed VN portrait stays a separate static sprite. All participants must use the updated protocol; mixed old/new builds are unsupported.
- Player capsules collide with the world, not with each other. Movement has a 350 ms input watchdog. Remote visuals interpolate without extrapolation.
- Direct IP only; no host migration, seamless reconnect/resume, encryption, or production abuse protection. Do not treat this prototype as a hardened public server.
- The minimal inventory contains the Scene 03 quest pearl, with host-only granting/owner snapshots and a read-only bag UI. No save/load, persistent quest/player identity, inventory equipment/trade/crafting, calendar, farming, school simulation, housing or relationships are implemented. The opening uses local cinematic actors; it does not move the shared preview NPC into a persistent school schedule.
- Automated network testing is on one Windows PC. WAN behavior, real ten-PC performance, and long-running stability remain unverified.

See [PROJECT_PLAN.md](PROJECT_PLAN.md) for phased scope and [ARCHITECTURE.md](ARCHITECTURE.md) for extension boundaries.
# Play in a browser

Play the [browser game on GitHub Pages](https://kanphob.github.io/last-train-of-memories/). The workflow on `main` exports the Godot game using Compatibility/WebGL 2. The browser supports solo play. Windows supports 1–10-player ENet host/join and the locally installed school room pack. See [WEB_DEPLOYMENT.md](WEB_DEPLOYMENT.md) for build instructions and [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md) for asset credits. Git LFS is required for the independent custom character model.

# Main and Debug

The start menu defaults to **Main** for the normal courtyard and original cast. **Debug** contains the work-in-progress Scene 03 plot with the new black-haired 3D heroine, her E conversation/portrait preview, Character Lab, experimental inventory and diagnostics. Leave the session before changing modes. Farming, school simulation and house building remain planned and are labeled accordingly. Both modes are available on the web; native co-op uses the host's selected mode.

