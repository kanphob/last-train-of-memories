# Scene 03 — การพบกันโดยบังเอิญ

A playable, requester-local opening at **08:27**, with **30 seconds of action before VN and 30 seconds after it**. Reading/choices and the reward card add user-controlled time. This is authored story time, not a world clock/calendar. Debug casts the independently rigged custom heroine; Main retains the original cast. No external dependencies or paid assets were added.

## Play

Choose **Debug → Scene 03** to host/start the prototype, or use the Debug courtyard HUD replay button. Native joiners receive the host's cast/mode and may request their own private opening from the Debug HUD.

Use E/Enter/Space/click to reveal/advance VN text and click one of four choices. The top-right exit button or Escape cancels before the reward, grants nothing, restores gameplay and permits restarting. After receipt, Escape/the return button leaves the reward card. Press **I** in gameplay to inspect the pearl. The protagonist currently displays as **คุณ**, configurable through `DialogueView.player_display_name`; the heroine stays **???** throughout this scene.

## Timeline and presentation

| Beat | Presentation |
| --- | --- |
| Intro 0–4 s | School/entrance establishing shot and looking-around animation |
| Intro 4–7.2 s | Male runs from the gate; female runs from the side passage, rounds the wall end and enters the crossing path |
| Intro 7.2–9.8 s | Both actors fall, books scatter; the heroine lands seated with close knees, and both roots stop at their landing cues |
| Intro 9.8–17 s | Protagonist gets up; heroine holds her supported seated pose, then stands from 13.5–15.95 s |
| Intro 17–25 s | Shoulder rub, look-behind, acknowledgement and head-shake reactions |
| Intro 25–30 s | Book/context insert, eye contact hold and white transition into VN |
| VN | Requested opening lines; a narrator describes the scattered books; four mysterious answers lead through distinct player/NPC reactions and converge on her urgent departure |
| Departure 0–8 s | Full kneeling to gather books, reverse kneeling to stand and a farewell gesture |
| Departure 8–15.5 s | Female turns/runs to the entrance, drops the pearl at 9 s; protagonist reaches/calls at 10.4 s; then a pearl insert shot |
| Departure 15.5–24.7 s | Approach, pause and a natural-duration 4.7 s pickup; pearl attaches to the hand |
| Departure 24.7–30 s | Held-item inspection and acknowledgement before the host grants one owner-only item |

Branch IDs are `help`, `confront`, `late`, `concern`. Their replies hint at recognition, being followed, uncertain memories, or the red glow. They do not reveal her name or create relationship/quest modifiers. All branches reach the same one-time item. `scene03_accident.tres` holds fifteen typed entries; only the first three requested lines are fixed verbatim.

Speaker roles still drive talking/listening with 0.24 s crossfades. A compact detailed portrait occupies the right side only in this event; the live camera frames both actors' heads/chests in the left two-thirds, above the choice panel. The original ordinary dialogue layout is unchanged. The `gather_books` event queues cosmetic choreography for the departure; it never grants a reward. Four stacked buttons fit 1280×720.

## Scene structure

`scene03_stage.tscn` has the two humanoids, a local CinematicCamera, replaceable walls and editable Paths/Marker3D nodes. FemaleStart → FemaleCorner → FemaleClear → FemaleContact goes around the end of the wall; contact occurs on its courtyard side. The departure route avoids the board. `Scene03Sequence` owns local acting/props/path interpolation; `OpeningCutscene` owns UI/phase/cancel cleanup. `CinematicCamera` smooths positions/orientation/lens. `assets/story/scene03_pacing.tres` shares timing with host validation. Phase age uses monotonic wall time so the loading frame cannot fast-forward the scene. This stage has no physics bodies and uses the existing light/sky.

`book_stack.tscn` contains two colored books, page inserts and a document sheet. It attaches to the female's humanoid left-hand bone. Scatter instances/tweens are local. `phoenix_pearl.tscn` attaches a small pendant to her chest, then reparents it into the stage for the fall/pickup. The prop combines a transparent red sphere, a gold broken attachment loop and a billboard phoenix engraving. The project-authored `assets/items/phoenix_mark.svg` also serves as the inventory icon. This is a stylized readable prop, not a glass/refraction simulation.

`OpeningCutscene` owns its local camera, overlays, actor visibility, props and cancellation cleanup. During the event it hides the requesting player's live visual and the courtyard preview NPC visual only on that machine. The original player physics root stays in place, host-locked. Closing/disconnecting restores the original camera/visibility and kills prop tweens. Other clients keep their normal viewport and gameplay; the stationary courtyard NPC remains available as the existing dialogue preview. The cinematic heroine running inside is not yet a persistent NPC schedule/location change.

## Authority and inventory

`Session/OpeningStory` (`OpeningAuthority`) is the sole network adapter for the chapter. A spawned peer without an existing ordinary conversation can begin. The host issues a monotonic run token and tracks INTRO → DIALOGUE → DEPARTURE → COMPLETE, one allowed branch and phase timestamps. Commands use reliable channel 0. Stale tokens, invalid phase/order, unlisted branches, direct early pickup and duplicate completion are ignored. Intro/departure have minimum elapsed-time guards; dialogue text remains skippable. Cancellation before completion removes the run and releases the host lock.

At accepted pickup the host calls `InventoryService.grant_opening_reward` with the requesting peer. Clients never provide item IDs, amounts, reward values or another recipient. The catalog Resource fixes the item and max stack 1; a separate entitlement key prevents repeated grants. `Session/Inventory` sends reliable authority-only item snapshots exclusively to the owner. Other players receive neither the item nor its GUI. This small service supports inspection only; no equipment, trade, use/drop, crafting, currencies or generalized inventory transactions are implemented.

**Progress and inventory currently last for the connection only.** Disconnect, leaving the host world or closing the game clears them; rejoining has a new peer identity. There is no save schema or authenticated persistent identity yet. Persistence remains the next foundation phase, so this does not claim to be a saved quest system.

## Validation

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/story-render-tests.log --script tests/story_tests.gd --quit-after 6000
& '.\tests\run_story_network_tests.ps1'
```

The scene test checks branch graphs, actual menu entry, private staging/camera, host action locks, collision/flash, four-button layout, a full concern branch, speaker roles, departure/drop/call/pickup, owner reward/idempotency, I/Escape inventory and cancellation/disconnect. Rendered runs capture menu/approach/flash/choices/departure/pearl/reward/inventory. The three-process ENet test exercises a full help branch, forged early/duplicate pickup, client movement bypass rejection, owner-only item data, a late observer and unaffected host movement. See `tests/TEST_RESULTS.md` for executed results.

Contact uses the same upright source excerpt over 1.2 s. Pickup now plays its 0.5–5.2 s source window at the natural 4.7 s duration. Added LookAround, RubShoulder, Acknowledge, Dismiss, KneelDown and ReachOut; KneelDown plays backward to stand. Carrying provides the held-item idle. Nine scripted cases are mapped; all source files remain intact. Runtime bone data and scripted actions remain local.

Books use a hand attachment during ordinary walk/run. Gathering uses a kneeling clip and prop tweens, and pickup hand alignment is approximate. The portraits are static drawings and the 3D mouth movement uses timed facial cues.
# Debug casting and browser playback

Launch the prototype from **Debug → Scene 03**. Debug assigns `custom_student_01` before the cinematic heroine enters the scene tree and selects her black-haired portrait expressions; the male protagonist, plot choices, props, routes and pearl entitlement remain the same. The default Main menu exposes the ordinary courtyard and keeps the original cast. Debug also offers story replay and the experimental inventory in its HUD.

Nanako's `expressions_v1` portraits are assigned per spoken entry in `src/app/debug_content.gd`. The sprite stays visible while her line is available to read and hides as soon as a player reply, narration or the choice pause starts. The four choices share her spoken question sprite. Each branch has its own portrait when Nanako responds.

Her 3D actor uses AshAuryn facial shapes at 30% and the relevant Luminestrial posture blended onto the dialogue animation. The pose layer moves the upper chest, shoulders, neck and head with a smooth transition. The collision uses the Hurt expression, and the hurried farewell uses Worried. Pose cues stay local to the stage and preserve the authored falls, book handling and actor routes.

| Nanako's line | Portrait |
| --- | --- |
| Immediately after the collision | Annoyed |
| Notices the scattered papers | Disappointed |
| Asks why the player is still staring | Suspicious |
| Responds to the offer to help | Gentle smile |
| Denies being followed | Angry |
| Responds to the player's sense of recognition | Thinking |
| Realizes the player saw the red glow | Surprised |
| Hurries to leave | Scared |

Presentation time now advances by bounded monotonic frame intervals. Heavy model/shader loading or a background browser tab cannot skip the approach/collision/recovery beats and leave the actors at their starting positions. The existing host phase guards still enforce at least 30 real seconds per acting half. Stalls may extend playback rather than shortening it.

The pearl is a hidden stage prop before the drop cue, with no attachment to the heroine. At the existing drop time it appears at the original release point and follows the same timed fall/bounce/pickup sequence. Geometry (glass, engraving and broken loop) is 30% of the former size: 5.1 cm glass diameter. Ground rest height follows the smaller radius without lowering the protagonist's feet. Hand inspection keeps this size; the host still grants one unchanged quest item.

Recovery choreography: contact at 7.2 s starts the protagonist's forward fall (1.4 s) and heroine's supported seated fall (1.05 s). Their root travel ends at 8.6 / 8.25 s respectively. Male get-up runs 9.8–16.8 s; the heroine holds her seated landing, then rises 13.5–15.95 s from a matching seated excerpt. Reactions start at 17 s, apology at 21.5 s, paper glance at 25 s and eye contact at 27 s. The 30 s intro / 30 s departure remain, excluding reading, with poses/routes on the same bounded manual clock.

For Scene 03 questions, voice-like performance completes before a 0.7 s camera-settle pause. Choice buttons then appear and stay until the player selects; advancing can skip the spoken question but cannot bypass that pause. Ordinary conversations keep their default immediate-choice behavior.
