extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if condition:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/dialogue_%s.png" % label) == OK, "capture_" + label)

func _facing(view: CharacterPresentation, target: Node3D) -> float:
	var direction := target.global_position - view.global_position
	direction.y = 0.0
	return (-view.global_basis.z).dot(direction.normalized())

func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session: TownSession = main.session
	var dialogue: DialogueView = main.dialogue
	_check(session.host_game(24679) == OK, "host")
	await create_timer(0.15).timeout
	var player := session.local_player()
	_check(player.presentation.definition.identity_id == &"main_m_01", "male_player")
	var npc := session.world.get_node("Classmate") as TownInteractable
	_check((npc.get_node("Visual") as CharacterPresentation).definition.identity_id == &"main_f_01", "female_npc")
	_check(npc.find_children("*", "Camera3D", true, false).is_empty(), "npc_has_no_player_camera")
	player.position = Vector3(8, 0, 8)
	session.request_interaction(npc.entity_id)
	_check(not dialogue.active, "distant_talk_rejected")
	player.position = npc.position + Vector3(0, 0.05, 2.3)
	player.camera_rig.yaw = 0
	player.camera_rig.pitch = -0.3
	await create_timer(0.4).timeout
	player.interaction._physics_process(0.0)
	_check(player.interaction.candidate == npc, "nearby_npc_prompt")
	await _capture("gameplay")
	var npc_presentation := npc.get_node("Visual") as CharacterPresentation
	player.presentation.rotation.y = PI
	npc_presentation.rotation.y = 0.0
	var camera_rotation := player.camera_rig.rotation
	var npc_origin := npc.global_position
	session.request_times.clear()
	Input.action_press("interact")
	await physics_frame
	await physics_frame
	Input.action_release("interact")
	_check(dialogue.active, "e_opens_dialogue")
	_check(dialogue.conversation.live_background and not dialogue.background.visible and dialogue.background.texture == null, "live_world_not_still_image")
	_check(root.get_camera_3d() == main.dialogue_camera.camera and main.dialogue_camera.previous == player.camera_rig.camera, "local_dialogue_camera_preserves_gameplay_camera")
	_check((player.camera_rig.camera.cull_mask & ThirdPersonRig.NAMEPLATE_LAYER) == 0, "nameplates_hidden_locally")
	_check(dialogue.speaker.text == "นักเรียนหญิง", "first_meeting_name_not_revealed")
	_check(dialogue.conversation.portrait.get_image().detect_alpha() == Image.ALPHA_BLEND, "portrait_has_transparent_alpha")
	_check(session.local_controls_blocked and not player.camera_rig.input_enabled, "local_controls_locked")
	_check(not player.talking and not npc.talking, "both_idle_during_fade_in")
	await create_timer(0.18).timeout
	_check(dialogue.modulate.a > 0.0 and dialogue.modulate.a < 1.0, "smooth_fade_in")
	_check(_facing(player.presentation, npc) > -0.95 and _facing(player.presentation, npc) < 0.999, "smooth_turn_not_snap")
	await create_timer(0.3).timeout
	_check(not dialogue.transitioning and is_equal_approx(dialogue.modulate.a, 1.0), "fade_completed")
	_check(dialogue.vn_presentation and dialogue.portrait.visible and dialogue.location.visible, "npc_line_uses_portrait_vn")
	_check(dialogue.body.visible_characters > 0 and dialogue.body.visible_characters < dialogue.body.get_total_character_count(), "typewriter")
	var before := Vector2(player.position.x, player.position.z)
	var sequence := session.snapshot_sequence
	_check(not player.talking and player.in_conversation and player.presentation.animator.current_animation == "authored/BreathingIdle", "male_listens_in_idle")
	_check(npc.talking and npc_presentation.animator.current_animation == "authored/TalkFemale", "female_separate_talking_clip")
	await create_timer(0.22).timeout
	_check(_facing(player.presentation, npc) > 0.99 and _facing(npc_presentation, player) > 0.99, "actors_face_each_other")
	_check(npc.position == npc_origin and player.camera_rig.rotation == camera_rotation, "turn_keeps_roots_and_camera")
	session._accept_speaker(1, 99)
	session._accept_speaker(12345, DialogueEntry.Speaker.PLAYER)
	_check(session.conversation_speakers[1] == DialogueEntry.Speaker.NPC and not session.conversation_speakers.has(12345), "invalid_speaker_and_unknown_reader_rejected")
	session._accept_input(1, Vector2.ONE, true, true, true)
	_check(player.input_direction == Vector2.ZERO and not player.jump_pending and not player.input_crouching, "host_blocks_actions_while_talking")
	var npc_time := npc_presentation.animator.current_animation_position
	Input.action_press("move_forward")
	await create_timer(0.15).timeout
	Input.action_release("move_forward")
	_check(before.distance_to(Vector2(player.position.x, player.position.z)) < 0.02, "movement_blocked")
	_check(session.snapshot_sequence > sequence, "world_keeps_running")
	_check(npc_presentation.animator.current_animation_position > npc_time, "npc_animates_while_reading")
	dialogue.advance()
	_check(not player.talking and not npc.talking, "both_idle_after_reveal")
	await _capture("intro")
	dialogue.advance()
	_check(dialogue.line_index == 1, "advance_line")
	dialogue.advance()
	_check(dialogue.choices.visible and dialogue.choices.get_child_count() == 2, "branch_choices")
	_check(not dialogue.vn_presentation and not dialogue.location.visible, "choices_use_gameplay_text_presentation")
	_check(not player.talking and not npc.talking, "both_idle_while_choosing")
	await _capture("choices")
	dialogue.choose(999)
	_check(dialogue.line_index == 1, "invalid_choice_ignored")
	(dialogue.choices.get_child(0) as Button).pressed.emit()
	_check(dialogue.line_index == 5 and dialogue.speaker.text == "คุณ", "choice_opens_player_reply")
	_check(player.talking and not npc.talking, "only_player_talks_in_reply")
	_check(player.presentation.animator.current_animation == "authored/TalkMale" and npc_presentation.animator.current_animation == "authored/FemaleIdle", "player_talk_female_idle_clips")
	await create_timer(0.3).timeout
	_check(not dialogue.vn_presentation and not dialogue.portrait.visible and dialogue.tint.modulate.a < 0.01, "player_reply_hides_portrait_and_world_dim")
	_check(dialogue.active and session.local_controls_blocked and dialogue.panel.anchor_top > 0.75, "subtitle_reply_keeps_conversation_lock")
	await _capture("player_reply")
	dialogue.advance()
	dialogue.advance()
	_check(dialogue.line_index == 2, "choice_branch")
	_check(not player.talking and npc.talking, "female_resumes_player_listens")
	_check(dialogue.speaker.text == "ซออึน", "name_revealed_in_introduction")
	_check(dialogue.vn_presentation, "npc_reply_restores_vn_presentation")
	dialogue.advance()
	dialogue.advance()
	_check(dialogue.line_index == 4, "branch_returns_to_goodbye")
	dialogue.advance()
	dialogue.advance()
	await create_timer(0.4).timeout
	_check(not dialogue.active and not session.local_controls_blocked, "conversation_completion_restores_gameplay")
	_check(not player.talking and not npc.talking and session.conversations.is_empty(), "completion_clears_talking")
	_check(not player.in_conversation and not npc.in_conversation, "completion_clears_facing_overrides")
	_check((player.camera_rig.camera.cull_mask & ThirdPersonRig.NAMEPLATE_LAYER) != 0, "nameplates_restored")
	session.request_times.clear()
	session.request_interaction(npc.entity_id)
	await create_timer(0.45).timeout
	dialogue.advance()
	dialogue.advance()
	dialogue.advance()
	(dialogue.choices.get_child(1) as Button).pressed.emit()
	_check(dialogue.line_index == 6 and player.talking and not npc.talking, "curious_choice_player_speaks")
	await create_timer(1.0).timeout
	_check(dialogue.active and player.talking and not npc.talking, "short_player_line_has_visible_speaking_hold")
	while dialogue.speech_remaining > 0.0:
		await process_frame
	_check(dialogue.active and not player.talking and not npc.talking, "automatic_speech_beat_finish_returns_both_idle")
	dialogue.advance()
	_check(dialogue.line_index == 3 and npc.talking and not player.talking, "curious_branch_npc_reply")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await create_timer(0.4).timeout
	_check(not dialogue.active and not session.local_controls_blocked and player.camera_rig.input_enabled, "escape_restores_gameplay")
	_check(not player.talking and not npc.talking, "escape_stops_talking")
	session.request_times.clear()
	session.request_interaction(npc.entity_id)
	_check(dialogue.active, "can_talk_again")
	session.leave_game()
	await create_timer(0.5).timeout
	_check(not dialogue.active and not session.local_controls_blocked and main.menu.visible, "disconnect_cancels_fade")
	main.free()
	print("DIALOGUE_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
