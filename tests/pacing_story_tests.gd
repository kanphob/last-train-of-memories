extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print("TEST_PASS " + label) if ok else printerr("TEST_FAIL " + label)
	if not ok:
		failures += 1

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/paced_%s.png" % label) == OK, "capture_" + label)

func _until_age(scene: OpeningCutscene, target: float) -> void:
	var deadline := Time.get_ticks_msec() + 65000
	while scene.active and scene.age < target and Time.get_ticks_msec() < deadline:
		await create_timer(0.04).timeout

func _until_mode(scene: OpeningCutscene, target: OpeningCutscene.Mode, timeout: float = 8.0) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000)
	while scene.active and scene.mode != target and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)

func _advance_until(view: DialogueView, index: int) -> void:
	for attempt in range(40):
		if view.line_index == index or view.transitioning:
			return
		view.advance()

func _head(view: CharacterPresentation) -> Vector3:
	var skeleton := view.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bone := skeleton.find_bone(view.model.get_meta("humanoid_bones")["head"])
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin + Vector3.UP * 0.08

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var session: TownSession = main.session
	var view: DialogueView = main.dialogue
	var scene: OpeningCutscene = main.opening_cutscene
	var pacing := Scene03Sequence.PACING
	_check(is_equal_approx(pacing.intro_duration + pacing.departure_duration, 60.0), "sixty_authored_seconds_excluding_vn")
	_check(OpeningAuthority.PACING == pacing and OpeningCutscene.CONVERSATION.compact_portrait, "host_and_presentation_share_pacing")
	main.port.value = 24685
	main.menu.modes.current_tab = 1
	for button: Node in main.menu.find_children("*", "Button", true, false):
		if button.text.begins_with("Scene 03"):
			button.pressed.emit()
	await create_timer(0.2).timeout
	var begin_tick := Time.get_ticks_msec()
	var player := session.local_player()
	var original_camera := scene.previous_camera
	var original_position := player.position
	var token := session.opening.local_run_id
	_check(scene.active and player.story_locked and not player.presentation.visible, "new_story_stages_and_locks_only_requester")
	_check(session.debug_mode and scene.female.definition.identity_id == &"custom_student_01", "debug_story_uses_new_student_rig")
	_check(not scene.pearl.visible and scene.pearl.get_parent() == scene.stage, "no_pearl_attached_to_heroine_before_drop")
	var bead := scene.pearl.get_node("Glass").mesh as SphereMesh
	_check(is_equal_approx(bead.radius, .0255) and is_equal_approx(bead.height, .051), "pearl_geometry_reduced_to_thirty_percent")
	var route_clear := true
	for sample in range(201):
		var at := scene.stage.female_route(lerpf(pacing.female_run_start, pacing.impact_time, sample / 200.0))
		for wall_name: String in ["Wall", "Corner"]:
			var wall := scene.stage.get_node(wall_name) as MeshInstance3D
			route_clear = route_clear and not wall.get_aabb().grow(0.22).has_point(wall.to_local(scene.stage.to_global(at + Vector3.UP)))
	_check(route_clear, "female_path_rounds_corner_without_crossing_wall")
	_check(scene.stage.mark("FemaleContact").z > 3.76, "contact_happens_after_wall_end")
	session.opening._accept_command(1, token, OpeningAuthority.Command.INTRO_DONE, &"")
	session.opening._accept_command(1, token, OpeningAuthority.Command.PICKUP, &"")
	_check(session.opening.runs[1].phase == OpeningAuthority.Phase.INTRO and session.inventory.local_items.is_empty(), "cannot_skip_thirty_second_intro_or_grant_early")
	await _capture("establish")
	await _until_age(scene, 6.9)
	_check(scene.male.state == "run" and scene.female.state == "run" and scene.female.position.x > -1.5, "both_runners_arrive_from_different_routes")
	await _capture("runners")
	await _until_age(scene, 8.0)
	_check(scene.impacted and scene.scattered.size() == 5 and scene.male.current_action == &"fall_forward" and scene.female.current_action == &"fall_seated", "collision_makes_both_characters_fall_and_scatters_books")
	await _capture("contact")
	await _until_age(scene, 12.0)
	_check(scene.male.current_action == &"get_up" and scene.female.current_action == &"fall_seated", "male_recovers_while_heroine_holds_a_seated_landing")
	await _capture("reactions")
	await _until_age(scene, 14.5)
	_check(scene.female.current_action == &"seated_get_up", "heroine_uses_matching_seated_to_standing_recovery")
	await _until_age(scene, 18.0)
	_check(scene.male.current_action == &"rub_shoulder" and scene.female.current_action == &"look_behind", "standing_reactions_use_shoulder_rub_and_look_behind")
	await _until_age(scene, 22.0)
	_check(scene.male.current_action == &"acknowledge" and scene.female.current_action == &"shake_head", "apology_uses_acknowledgement_and_head_shake")
	await _until_age(scene, 29.6)
	_check(scene.flash.color.a > 0.9, "white_transition_after_reaction_holds")
	await _until_mode(scene, OpeningCutscene.Mode.DIALOGUE)
	_check(scene.mode == OpeningCutscene.Mode.DIALOGUE and Time.get_ticks_msec() - begin_tick >= 29700, "intro_runs_for_thirty_real_seconds")
	if scene.mode != OpeningCutscene.Mode.DIALOGUE:
		main.session.leave_game()
		main.free()
		quit(1)
		return
	await create_timer(0.48).timeout
	_check(view.active and view.speaker.text == "???" and scene.female.state == "talk" and scene.male.state == "idle", "vn_keeps_unknown_name_and_speaker_specific_animation")
	_check(view.portrait.visible and view.portrait.texture == scene.active_conversation.portrait_expressions["annoyed"], "impact_shows_nanako_annoyed_portrait")
	if DisplayServer.get_name() != "headless":
		var safe := Rect2(Vector2(root.size) * Vector2(0.03, 0.04), Vector2(root.size) * Vector2(0.66, 0.40))
		_check(safe.has_point(scene.camera.unproject_position(_head(scene.female))), "speaking_heroine_head_clear_of_ui")
		_check(scene.camera.shot == &"dialogue_npc_close" and scene.camera.fov < 38, "speaking_heroine_is_zoomed_in")
	# Reveal the whole line for the rendered screenshot.
	if view.body.visible_characters < view.body.get_total_character_count():
		view.advance()
	await _capture("dialogue_pair")
	_advance_until(view, 1)
	_check(not view.portrait.visible and not view.vn_presentation, "apology_immediately_hides_nanako")
	_advance_until(view, 3)
	_check(not view.portrait.visible and not view.vn_presentation, "narration_immediately_hides_nanako")
	_advance_until(view, 4)
	_check(not view.choices.visible and scene.female.conversation_speaking, "question_gets_a_spoken_beat_before_choices")
	_check(view.portrait.visible and view.portrait.texture == scene.active_conversation.portrait_expressions["suspicious"], "spoken_question_shows_nanako_suspicious_portrait")
	view.choose(5)
	_check(view.line_index == 4, "early_choice_is_rejected_during_question")
	view.advance()
	_check(not view.choices.visible and not scene.female.conversation_speaking, "skipping_question_starts_camera_pause_without_showing_buttons")
	_check(not view.portrait.visible and not view.vn_presentation, "portrait_hides_before_choice_buttons")
	var choice_pause_start := Time.get_ticks_msec()
	while not view.choices.visible and Time.get_ticks_msec()-choice_pause_start < 5000:
		await process_frame
	print("CHOICE_PAUSE_OBSERVED_MS=", Time.get_ticks_msec()-choice_pause_start, " CAMERA=", scene.camera.shot)
	_check(Time.get_ticks_msec()-choice_pause_start >= 650 and scene.camera.shot == &"dialogue_two_shot", "choice_pause_leaves_time_for_wide_camera_to_settle")
	_check(view.choices.visible and view.choices.get_child_count() == 4, "all_four_branches_preserved")
	await _capture("choices_pair")
	(view.choices.get_child(3) as Button).pressed.emit()
	_check(scene.male.state == "talk" and scene.female.state == "idle", "player_reply_still_switches_speaker")
	_check(not view.portrait.visible and not view.vn_presentation, "choice_player_reply_has_no_portrait")
	_advance_until(view, 12)
	await create_timer(0.45).timeout
	_check(view.portrait.visible and view.portrait.texture == scene.active_conversation.portrait_expressions["surprised"], "red_glow_reply_shows_nanako_surprised_portrait")
	if view.body.visible_characters < view.body.get_total_character_count():
		view.advance()
	await _capture("nanako_red_glow")
	_advance_until(view, 14)
	_check(scene.stage.gathering_requested, "book_gather_event_queued_for_choreography")
	view.advance()
	view.advance()
	await _until_mode(scene, OpeningCutscene.Mode.DEPARTURE)
	var departure_tick := Time.get_ticks_msec()
	await _until_age(scene, 1.6)
	_check(scene.female.current_action == &"kneel_down", "authored_book_gather_kneel")
	await _capture("gather")
	await _until_age(scene, 4.0)
	var reverse_at := scene.female.animator.current_animation_position
	await create_timer(0.2).timeout
	_check(scene.female.current_action_speed < 0 and scene.female.animator.current_animation_position < reverse_at, "kneel_reverses_smoothly_to_stand")
	await _until_age(scene, 9.4)
	_check(scene.detached and scene.female.state == "run" and scene.pearl.visible and scene.pearl.get_parent() == scene.stage, "hurried_exit_reveals_and_drops_the_small_pearl")
	await _capture("departure")
	await _until_age(scene, 11.0)
	_check(scene.male.current_action == &"reach_out" and scene.subtitle.text.contains("นี่เธอ !!!"), "reaching_call_has_readable_hold")
	await _capture("call")
	await _until_age(scene, 14.5)
	_check(not scene.female.visible, "heroine_enters_school_before_pickup")
	await _capture("pearl_insert")
	await _until_age(scene, 22.0)
	_check(absf(scene.male.position.y) < .001 and scene.stage.drop_end.y - bead.radius > .0355 and scene.stage.drop_end.y - bead.radius < .037, "small_bead_sits_above_paving_without_sinking_player_feet")
	_check(scene.pickup_started and scene.male.current_action == &"pickup", "pickup_plays_at_natural_excerpt_duration")
	await _capture("pickup")
	await _until_age(scene, 26.0)
	_check(scene.male.current_action == &"carry_books" and scene.pearl.get_parent() is BoneAttachment3D, "pearl_inspection_hold_attached_to_hand")
	_check(scene.pearl.visible and scene.pearl.scale.is_equal_approx(Vector3.ONE) and is_equal_approx(bead.radius, .0255), "pickup_retains_small_item_size")
	await _capture("inspect")
	await _until_age(scene, 29.0)
	_check(session.inventory.local_items.is_empty(), "no_reward_before_thirty_second_departure")
	await _until_mode(scene, OpeningCutscene.Mode.REWARD)
	_check(Time.get_ticks_msec() - departure_tick >= 29700 and scene.reward.visible, "departure_runs_for_thirty_real_seconds")
	_check(session.inventory.local_items.get(&"phoenix_glass_pearl", 0) == 1, "host_grants_one_pearl_after_full_sequence")
	await _capture("reward")
	session.opening._accept_command(1, token, OpeningAuthority.Command.PICKUP, &"")
	_check(session.inventory.local_items.get(&"phoenix_glass_pearl", 0) == 1, "duplicate_reward_stays_idempotent")
	scene._cleanup()
	await process_frame
	_check(root.get_camera_3d() == original_camera and player.presentation.visible and not session.local_controls_blocked, "camera_visibility_and_controls_restore")
	_check(player.position.distance_to(original_position) < 0.05 and (player.camera_rig.camera.cull_mask & ThirdPersonRig.NAMEPLATE_LAYER) != 0, "no_authoritative_teleport_or_nameplate_leak")
	_key(KEY_I)
	await process_frame
	_check(main.inventory_view.visible and main.inventory_view.list.get_child_count() == 1, "pearl_visible_in_inventory")
	_key(KEY_ESCAPE)
	await process_frame
	session.leave_game()
	await create_timer(0.1).timeout
	session.host_game(24685)
	await create_timer(0.1).timeout
	session.opening.request_start()
	await create_timer(0.2).timeout
	_key(KEY_ESCAPE)
	await create_timer(0.1).timeout
	_check(not scene.active and not session.local_player().story_locked and session.inventory.local_items.is_empty(), "long_scene_remains_cancellable_without_reward")
	session.opening.request_start()
	await create_timer(0.1).timeout
	session.leave_game()
	_check(not scene.active and main.menu.visible, "disconnect_cleans_choreography_and_camera")
	main.free()
	print("STORY_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
