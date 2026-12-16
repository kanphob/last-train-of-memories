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
	_check(story.portrait_expressions["curious"] == definition.portrait_expressions["curious"], "debug_plot_uses_new_portrait_set")
	_check(story.conversation_id == OpeningCutscene.CONVERSATION.conversation_id and story.entries[4].choices == OpeningCutscene.CONVERSATION.entries[4].choices, "story_choices_and_reward_id_stay_compatible")
	_check(OpeningCutscene.CONVERSATION.portrait != definition.portrait_expressions["neutral"] and OpeningCutscene.CONVERSATION.entries[0].portrait_expression == "neutral", "production_story_resource_not_mutated")
	main.opening_cutscene._cancel()
	await process_frame
	_check(not main.opening_cutscene.active and not session.local_player().story_locked, "debug_story_cancel_cleans_up")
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
	main.menu.play_requested.emit(false, false)
	_check(not session.debug_mode and session.world.get_node("Classmate/Visual").definition.identity_id == &"main_f_01", "debug_to_main_has_no_cast_leak")
	session.leave_game()
	# Same path used by host-authorized initial-world RPC, before spawning.
	session.debug_mode = false
	session._initial_world(true)
	_check(session.debug_mode and session.world.get_node("Classmate/Visual").definition.identity_id == &"custom_student_01", "initial_world_applies_host_mode_before_npc_ready")
	session.leave_game()
	main.free()
	print("MODE_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
