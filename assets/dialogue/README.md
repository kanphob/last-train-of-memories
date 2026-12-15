# Classmate conversation preview

The new opening uses the same renderer with a separate `scene03_accident.tres`: unknown **???**, four mysterious branches, explicit player answers, a cosmetic `gather_books` event and a host-approved pearl reward through the story service. See `../../scenes/story/README.md`. It launches from **New Story**, Join or the HUD's Scene 03 button; this document's original E preview remains available. `DialogueView.player_display_name` supplies **คุณ** until player naming is added. `allow_cancel=false` prevents an ordinary dialogue-close action from awarding anything; the opening's own exit/Escape handler cancels the chapter without a reward.

The player uses `male_student.tres`. `scenes/npcs/classmate.tscn` is a stationary female NPC using `female_student.tres`, placed at `(-1.3, 0, -1.5)` in the test courtyard. She has an interaction collider and no player camera/input/network identity. This is a conversation preview, not NPC schedules/navigation/school simulation.

## Playing

Host or join, walk forward toward the female classmate, and press **E** when `คุยกับนักเรียนหญิง` appears. Nearby conversational targets in front of the camera can be selected without precise crosshair aim. The host still validates entity, distance (3 m), line of sight and cooldown.

The requester gets a reliable conversation-ID response. Only that client's visual novel opens; other players keep playing and the shared world does not pause. A host starting a conversation also sees it only locally. Two players can talk to the same stationary NPC independently. No choices grant rewards or alter authoritative/persistent state.

Host acceptance turns both visual pivots toward their counterpart using exponential yaw smoothing (speed 8). Physics roots, feet positions and the local camera stay in place. The current speaker uses male `authored/TalkMale` (`Talking.fbx`) or female `authored/TalkFemale` (`Talking (2).fbx`); the listener uses their authored Idle. `DialogueEntry.speaker_role` identifies NPC/PLAYER/NONE independently of the visible name. `DialogueView.performance_changed` selects the actor while text reveals and sends NONE after text completion/skip, during choices and at close. Fade-in begins with both idle. Animation changes use a configurable 0.24 s crossfade. Talking (5) stays archived for sitting.

Host membership locks movement/jump/crouch even while the reading player is idle. The local view updates its performance immediately and sends only a reliable speaker-role cue; the host accepts valid roles only from an active participant. Portraits, text, choices, line indices and camera/bone transforms are never transmitted. Late join receives current memberships/roles. Closing/Escape and disconnect clear membership/facing; the NPC smoothly returns to its original yaw when no reader remains. A crouched player stands before talking only if there is headroom.

For simultaneous independent conversations, each reader's NPC faces that reader and follows that view's speaker. An observer with no conversation sees the lowest active peer ID as NPC focus. Other player characters retain their individual speaking/listening states. This avoids competing local stories rotating one counterpart back and forth. The detailed portrait stays static. There is no lip/facial animation, voice timing, gaze IK or authored foot-turn motion.

The dialogue fades in over 0.4 s and out over 0.3 s. The user-selected presentation is the detailed 2D portrait/textbox over the **live gameplay world**, using the same camera. No screenshot background, second world or extra viewport is used. NPC animation, players, drifting clouds and foliage continue in real time. Local movement, jumping, interactions and camera input are blocked while reading; controls restore on completion/Escape. Nameplates use visual layer 20, hidden only in the local camera during dialogue and restored afterward. Disconnecting cancels the view and pending transition immediately.

Use **E**, **Enter**, **Space**, **อ่านต่อ**, or click the background to reveal/advance text. Select a choice with the mouse; Escape returns to gameplay. Choice-button focus supports standard Godot keyboard navigation. The typewriter reveals 42 characters/second. Thai text uses Windows system font fallbacks (Leelawadee UI/Tahoma first) without redistributing a font dependency. Buttons are independent controls, so choosing does not also skip a line.

## Speaker-dependent presentation

Only NPC dialogue lines show the VN portrait, location and world dimming. PLAYER lines and NONE/narration use a compact dark text panel over the undimmed live world, with no portrait or static VN background. Revealed choices also hide the portrait. NPC lines retain their portrait while the player reads; the next role/choice changes the mode. Portrait/dimming crossfade over 0.18 seconds. This mode uses the explicit entry role, not the character's display name or typewriter completion, and does not close the active conversation or release its movement lock. Long text can expand upward without pushing controls outside the viewport.

The new black-haired `custom_student_01` has a separate generated transparent sprite in `assets/characters/custom_student/portraits/student_neutral_v1.png`, also assigned in its CharacterDefinition. Open the independent character scene with F6 and press E for a local art-review conversation covering NPC/player/choices/narration. It uses the same DialogueView and crossfaded talk/idle, without spawning a session or replacing the existing heroine/portrait. Its source reference and generation prompt are retained alongside the character. `tests/dialogue_presentation_tests.gd` exercises this preview and missing-portrait/static-background fallbacks.

## Editing and art replacement

`classmate_greeting.tres` is a `DialogueConversation` Resource. It contains speaker/location, separate background/portrait textures and typed `DialogueEntry` Resources. Each entry contains actor role, text, next-entry index (`-1` ends), optional speaker-name override and label-to-entry choices. The seven-entry/two-branch Thai scene is a first meeting at school: **นักเรียนหญิง** hesitates over recognizing the player and later introduces herself as **ซออึน**. Each choice first displays a PLAYER reply with speaker name **คุณ**, then returns to her response/name reveal. The original mystery remains. No established relationship, quest or persistent first-meeting flag is assumed.

The portrait `art/classmate_vn_neutral_v1.png` remains a detailed, semi-realistic sprite based on the user's face reference and gameplay uniform, with true transparent alpha. It stays a static portrait while the actual world behind it animates. The user-designated base remains in `../art_reference/CHARACTER_IDENTITY.md`; no image service is needed at runtime. Multiple expressions, animated portraits and voice playback remain unfinished.

`DialogueConversation.live_background` defaults to true. For a future explicitly static-background event, set it false and assign `background`; DialogueView still supports that mode. The current greeting has no background texture dependency, so its old still is neither displayed nor assigned to the TextureRect. `art/courtyard.png` remains an optional offline art/export artifact.

To export a still of the current courtyard, use `tools/capture_courtyard.gd` and reimport the PNG. This leaves portraits/reference intact and does not change the live-dialogue mode. See `../../scenes/world/README.md` for lighting and environment structure.

`tools/render_dialogue_assets.gd` regenerates only the older model-derived portrait and courtyard background; it does not overwrite the detailed generated portrait or face reference. Run it with a rendering-capable Godot executable (without `--headless`), then let the editor import the PNGs. Art-generation tools are not required for normal play.

```powershell
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --path . --log-file test-results/dialogue-art.log --script tools/render_dialogue_assets.gd
& '.\.tools\godot\Godot_v4.8-stable_win64_console.exe' --headless --path . --log-file test-results/dialogue-test.log --script tests/dialogue_tests.gd
```

Run the dialogue test without `--headless` for screenshots of gameplay, dialogue, choices and the player reply under `test-results/dialogue_*.png`. Tests cover both branches' speaker roles, facing, typewriter/skip/choice idle, fades/control locks and cleanup. `tests/conversation_pose_tests.gd` checks actual bone-pose continuity across talk/idle crossfades on both rigs, intermediate/final yaw and NPC facing restoration. The ENet suite checks local UI isolation; `tests/run_action_network_tests.ps1` also verifies simultaneous readers with different NPC facing targets, relayed speaker changes, late join and close/disconnect cleanup across three processes.
