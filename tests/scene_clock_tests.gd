extends SceneTree
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stage := OpeningCutscene.STAGE.instantiate() as Scene03Sequence
	root.add_child(stage)
	stage.play_intro()
	stage.last_tick -= 60000
	stage._process(60.0)
	var intro_ok := stage.age <= 0.1 and not stage.impacted and stage.mode == Scene03Sequence.Mode.INTRO
	print(("TEST_PASS " if intro_ok else "TEST_FAIL ") + "long_model_or_background_hitch_does_not_skip_intro")
	var animation_ok := stage.male.animator.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL and stage.male.animator.current_animation_position <= .101
	print(("TEST_PASS " if animation_ok else "TEST_FAIL ") + "staged_animation_uses_same_bounded_clock_as_routes")
	stage.play_departure()
	stage.last_tick -= 60000
	stage._process(60.0)
	var departure_ok := stage.age <= 0.1 and not stage.detached and stage.mode == Scene03Sequence.Mode.DEPARTURE
	print(("TEST_PASS " if departure_ok else "TEST_FAIL ") + "background_hitch_does_not_skip_pickup_or_grant")
	stage.free()
	var failures := int(not intro_ok) + int(not departure_ok) + int(not animation_ok)
	print("SCENE_CLOCK_TESTS_COMPLETE checks=3 failures=%d" % failures)
	quit(0 if failures == 0 else 1)
