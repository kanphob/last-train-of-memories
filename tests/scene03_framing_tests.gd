extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print("TEST_PASS " + label) if ok else printerr("TEST_FAIL " + label)
	if not ok:
		failures += 1

func _run() -> void:
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	main.session.debug_mode = true
	main.session.host_game(24702)
	main.session.opening.request_start()
	var cutscene: OpeningCutscene = main.opening_cutscene
	var stage := cutscene.stage
	stage.male.position = stage.mark("MaleRecover")
	stage.female.position = stage.mark("FemaleRecover")
	stage.play_dialogue()
	cutscene.mode = OpeningCutscene.Mode.DIALOGUE
	main.dialogue.begin(cutscene.active_conversation)
	await create_timer(0.5).timeout
	main.dialogue._show_line(4)
	main.dialogue.advance()
	await create_timer(0.9).timeout
	var safe := Rect2(Vector2(root.size) * Vector2(0.02, 0.03), Vector2(root.size) * Vector2(0.68, 0.40))
	for actor: CharacterPresentation in [stage.male, stage.female]:
		var skeleton := actor.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		for human: String in ["head", "chest"]:
			var bone := skeleton.find_bone(actor.model.get_meta("humanoid_bones")[human])
			var point := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			_check(safe.has_point(stage.camera.unproject_position(point)), str(actor.name) + "_" + human + "_clear_of_choices_and_portrait")
	_check(is_equal_approx(main.dialogue.portrait.anchor_left, 0.73) and main.dialogue.choices.get_child_count() == 4, "compact_portrait_and_all_choices")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/paced_framing_choices.png") == OK, "capture_visible_pair")
	main.session.leave_game()
	main.free()
	print("FRAMING_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
