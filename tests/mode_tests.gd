extends SceneTree
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/mode_" + label + ".png") == OK, "capture_" + label)

func _run() -> void:
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	var session: TownSession = main.session
	_check(main.menu.modes.get_tab_count() == 2 and main.menu.modes.current_tab == 0, "main_is_default_and_two_modes_exist")
	_check(main.menu.modes.get_tab_title(0) == "Main" and main.menu.modes.get_tab_title(1) == "Debug", "explicit_mode_names")
	var buttons: Array[Button] = []
	for child: Node in main.menu.modes.get_node("Debug").get_children():
		if child is Button:
			buttons.append(child)
	var labels: Array[String] = []
	for button: Button in buttons:
		labels.append(button.text)
	_check(labels == ["1. Scene Start", "2. Sandbox (Freewalk)", "3. VN Scene Test", "4. Character Lab", "5. Map Lab"], "debug_has_exactly_five_entry_points_in_order")
	await _capture("main_menu")
	main.menu.play_requested.emit(false, false)
	await create_timer(0.3).timeout
	_check(not session.debug_mode and session.ready_for_input, "main_launches_normal_world")
	var npc: CharacterPresentation = session.world.get_node("Classmate/Visual")
	_check(npc.definition.identity_id == &"main_f_01", "main_keeps_original_npc")
	_check(session.local_player().presentation.definition.identity_id == &"main_m_01", "player_stays_male")
	_check(not main.debug_label.visible and not main.debug_story_button.visible and not main.debug_inventory_button.visible, "main_hides_prototype_hud")
	main._toggle_inventory()
	_check(not main.inventory_view.visible, "main_does_not_open_prototype_inventory")
	await _capture("main_world")
	session.leave_game()
	await process_frame
	main.menu.modes.current_tab = 1
	_check(not main.menu.address.visible and not main.menu.port.visible and not main.menu.status_label.visible, "debug_menu_hides_main_connection_controls")
	await _capture("debug_menu")
	main.menu.play_requested.emit(true, false)
	await create_timer(0.3).timeout
	npc = session.world.get_node("Classmate/Visual")
	_check(session.debug_mode and main.menu.modes.current_tab == 1, "debug_launch_sets_session_mode")
	_check(npc.definition.identity_id == &"custom_student_01" and npc.model.get_meta("independent_rig", false), "debug_world_has_actual_new_rig")
	var showcase := session.world.get_node("MengmengShowcase/Visual") as CharacterPresentation
	_check(showcase.definition.identity_id == &"custom_student_02" and not showcase.is_fallback, "debug_courtyard_contains_mengmeng_art_showcase")
	_check(main.debug_label.visible and main.debug_story_button.visible and main.debug_inventory_button.visible, "debug_shows_diagnostics_and_prototypes")
	var definition := DebugContent.student()
	session.local_player().position = session.world.get_node("Classmate").position + Vector3(0, 0.06, 2.2)
	await create_timer(0.3).timeout
	session.request_interaction("npc:main_f_01")
	await create_timer(0.5).timeout
	_check(main.dialogue.active and main.dialogue.conversation.conversation_id == &"custom_student_art_preview", "debug_e_uses_custom_identity_dialogue")
	_check(main.dialogue.portrait.texture == definition.portrait_expressions["greeting"] and npc.conversation_speaking, "custom_portrait_and_talking_match_world_actor")
	await _capture("debug_talk")
	main.dialogue.dismiss_immediately()
	session.opening.request_start()
	await create_timer(0.2).timeout
	_check(main.opening_cutscene.active and main.opening_cutscene.female.definition == definition, "debug_plot_casts_new_heroine")
	_check(main.opening_cutscene.male.definition.identity_id == &"main_m_01", "debug_plot_keeps_original_protagonist")
	var story: DialogueConversation = main.opening_cutscene.active_conversation
	_check(story.portrait.resource_path.ends_with("/expressions_v1/neutral.png"), "debug_plot_uses_new_portrait_set")
	var intended: Dictionary[int, String] = {0: "annoyed", 2: "disappointed", 4: "suspicious", 13: "scared"}
	var answers: Dictionary[StringName, String] = {&"help": "gentle_smile", &"confront": "angry", &"late": "thinking", &"concern": "surprised"}
	for label: String in story.entries[4].choices:
		var player_line := story.entries[story.entries[4].choices[label]]
		intended[player_line.next_line] = answers[story.entries[4].choice_ids[label]]
	for index: int in intended:
		var entry := story.entries[index]
		var texture := story.portrait_for(entry)
		_check(entry.speaker_role == DialogueEntry.Speaker.NPC and texture != null and texture.resource_path.ends_with("/expressions_v1/%s.png" % intended[index]), "scene03_portrait_matches_line_%d" % index)
	_check(story.conversation_id == OpeningCutscene.CONVERSATION.conversation_id and story.entries[4].choices == OpeningCutscene.CONVERSATION.entries[4].choices, "story_choices_and_reward_id_stay_compatible")
	_check(OpeningCutscene.CONVERSATION.portrait != story.portrait and OpeningCutscene.CONVERSATION.entries[0].portrait_expression == "neutral", "production_story_resource_not_mutated")
	# Jump the local preview into dialogue to exercise cancellation with a portrait on screen.
	main.opening_cutscene._on_phase(session.opening.local_run_id, OpeningAuthority.Phase.DIALOGUE)
	_check(main.dialogue.active and main.dialogue.conversation == story and main.dialogue.portrait.visible, "debug_story_portrait_open_before_cancel")
	main.opening_cutscene._cancel()
	await process_frame
	_check(not main.opening_cutscene.active and not main.dialogue.active and not main.dialogue.is_visible_in_tree() and not session.local_player().story_locked, "debug_story_cancel_cleans_up")
	main._toggle_inventory()
	_check(main.inventory_view.visible, "debug_inventory_is_available")
	main.inventory_view.close()
	session.leave_game()
	await process_frame
	main._launch_lab()
	_check(is_instance_valid(main.character_lab) and not main.menu.visible, "character_lab_opens_from_debug_menu")
	main.character_lab.start_motion_review()
	await create_timer(0.1).timeout
	_check(main.character_lab.motion_review, "lab_motion_controls_remain_available")
	main._close_lab()
	await process_frame
	_check(not is_instance_valid(main.character_lab) and main.menu.visible and main.menu_backdrop.visible, "lab_back_restores_menu")
	buttons[2].pressed.emit()
	await create_timer(0.45).timeout
	_check(main.opening_cutscene.preview_only and main.dialogue.active and main.dialogue.conversation.conversation_id == &"scene03_accident", "vn_test_opens_scene03_at_dialogue")
	_check(session.opening.runs.is_empty() and session.inventory.local_items.is_empty() and main.opening_cutscene.female.definition == definition, "vn_test_uses_debug_cast_without_story_or_rewards")
	main.dialogue.advance()
	await _capture("standalone_vn_test")
	main.dialogue._show_line(4)
	_check(main.dialogue.choices.get_child_count() == 4, "vn_test_builds_real_branch_choices")
	main.dialogue.advance()
	await create_timer(main.dialogue.conversation.choice_pause_seconds + 0.16).timeout
	var choice := main.dialogue.choices.get_child(0) as Button
	_check(choice.is_visible_in_tree(), "vn_test_choices_respect_dialogue_timing")
	choice.pressed.emit()
	_check(main.dialogue.line_index != 4 and session.opening.runs.is_empty(), "vn_test_choice_advances_locally")
	main.opening_cutscene._cancel()
	await process_frame
	_check(not session.active and main.menu.visible and not main.dialogue.active, "closing_vn_test_returns_to_debug_menu")
	buttons[4].pressed.emit()
	var expected_scenes := 7 if SchoolRoom.local_pack_available() else 1
	_check(main.asset_library != null and main.asset_library.scene_picker.item_count == expected_scenes, "map_lab_opens_courtyard_and_available_rooms")
	main.asset_library.back_requested.emit()
	await process_frame
	main.menu.play_requested.emit(false, false)
	_check(not session.debug_mode and session.world.get_node("Classmate/Visual").definition.identity_id == &"main_f_01", "debug_to_main_has_no_cast_leak")
	session.leave_game()
	# Same path used by host-authorized initial-world RPC, before spawning.
	session.debug_mode = false
	session._initial_world(true)
	_check(session.debug_mode and session.world.get_node("Classmate/Visual").definition.identity_id == &"custom_student_01", "initial_world_applies_host_mode_before_npc_ready")
	session.leave_game()
	await process_frame
	buttons[0].pressed.emit()
	await create_timer(0.25).timeout
	_check(main.opening_cutscene.active and main.opening_cutscene.mode == OpeningCutscene.Mode.INTRO and session.opening.local_run_id > 0, "scene_start_plays_full_intro_in_solo")
	main.opening_cutscene._cancel()
	session.leave_game()
	main.free()
	print("MODE_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
