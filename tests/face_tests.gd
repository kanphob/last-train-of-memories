extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _value(face: CharacterFace, channel: String) -> float:
	for binding: Dictionary in face.bindings:
		if binding["channel"] == channel:
			return (binding["mesh"] as MeshInstance3D).get_blend_shape_value(binding["index"])
	return -1.0

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/face_" + label + ".png") == OK, "capture_" + label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	main.menu.port.value = 24704
	main._launch_game(true, false)
	main.session.opening.request_start()
	var cutscene: OpeningCutscene = main.opening_cutscene
	var stage := cutscene.stage
	stage.male.position = stage.mark("MaleRecover")
	stage.female.position = stage.mark("FemaleRecover")
	stage.play_dialogue()
	cutscene.mode = OpeningCutscene.Mode.DIALOGUE
	var view: DialogueView = main.dialogue
	view.begin(cutscene.active_conversation)
	await create_timer(.3).timeout
	# Hold text reveal while testing performance; asset-upload hitches can reveal
	# the entire short line in one frame on a fast headless renderer.
	view.set_process(false)
	view._show_line(0)
	await create_timer(.3).timeout
	var female := stage.female.face
	var male := stage.male.face
	_check(female.imported_keys.size() == 12 and female.bindings.size() == 16, "custom_rig_exports_twelve_imported_and_four_base_facial_targets")
	_check(_value(male, "mouth") >= 0.0, "male_vrm_mouth_target_found")
	_check(_value(female, "mouth") > .01 and _value(male, "mouth") < .001, "only_female_speaker_moves_mouth")
	_check(_value(female, "aa_annoyed") > .26 and _value(female, "aa_annoyed") <= .31, "story_drives_imported_annoyance_at_thirty_percent")
	_check(stage.heroine_pose.pose_id == "19b" and not stage.heroine_pose.targets.is_empty(), "collision_reply_layers_cute_pose_over_talking")
	var low := 1.0
	var high := 0.0
	for sample in range(12):
		female.update(1.0/60.0, true, true)
		low = minf(low, _value(female, "mouth"))
		high = maxf(high, _value(female, "mouth"))
	_check(high-low > .04 and high <= .58, "mouth_changes_with_bounded_speaking_cycle")
	await _capture("npc_close")
	# Exercise a naturally revealed short line, rather than freezing reveal:
	# its speaking beat must remain visible after the camera arrives.
	var original_text := view.conversation.entries[0].text
	view.conversation.entries[0].text = "อืม..."
	view._show_line(0)
	view.set_process(true)
	await create_timer(.9).timeout
	_check(view.body.visible_characters >= view.body.get_total_character_count() and view.speech_remaining > .5, "short_line_reveals_before_speech_beat_ends")
	_check(stage.female.conversation_speaking and _value(female, "mouth") > .01 and _value(male, "mouth") < .005, "short_line_keeps_only_speaker_mouth_visible_after_camera_arrives")
	view.set_process(false)
	var remaining := view.speech_remaining
	view._process(5.0)
	_check(is_equal_approx(view.speech_remaining, remaining-.1), "loading_hitch_cannot_skip_the_spoken_beat")
	view.set_process(true)
	await create_timer(1.8).timeout
	_check(not stage.female.conversation_speaking and _value(female, "mouth") < .005, "finished_beat_returns_to_idle_without_changing_line")
	view.conversation.entries[0].text = original_text
	view.set_process(false)
	view._show_line(0)
	view.advance()
	await create_timer(.5).timeout
	# Below .005 is under 0.030 mm of the custom lip target: visually closed,
	# while allowing the last subpixel tail of the exponential blend.
	_check(_value(female, "mouth") < .005 and _value(female, "aa_annoyed") > .26, "reading_stops_mouth_but_preserves_expression")
	view._show_line(1)
	await create_timer(.65).timeout
	_check(_value(male, "mouth") > .01 and _value(female, "mouth") < .002, "male_reply_moves_only_male_mouth")
	_check(_value(female, "aa_annoyed") < .002 and stage.heroine_pose.pose_id.is_empty(), "old_expression_and_pose_fade_out_on_speaker_change")
	await _capture("male_close")
	view._show_line(6)
	await create_timer(.5).timeout
	_check(_value(female, "aa_gentle_smile") > .26 and stage.heroine_pose.pose_id == "01", "help_reply_has_imported_smile_and_pose")
	view._show_line(10)
	await create_timer(.5).timeout
	_check(_value(female, "aa_curious") > .26 and _value(female, "aa_gentle_smile") < .005, "memory_reply_crossfades_to_imported_curious_expression")
	view._show_line(3)
	await create_timer(.5).timeout
	_check(_value(female, "mouth") < .002 and _value(male, "mouth") < .002, "narration_keeps_both_mouths_still")
	view.dismiss_immediately()
	await process_frame
	_check(not cutscene.active and not main.dialogue_camera.active, "close_restores_gameplay_without_facial_or_camera_scene_leaks")
	main.session.leave_game()
	main.free()
	print("FACE_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
