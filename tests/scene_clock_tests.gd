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
	stage.play_departure()
	stage.last_tick -= 60000
	stage._process(60.0)
	var departure_ok := stage.age <= 0.1 and not stage.detached and stage.mode == Scene03Sequence.Mode.DEPARTURE
	print(("TEST_PASS " if departure_ok else "TEST_FAIL ") + "background_hitch_does_not_skip_pickup_or_grant")
	stage.free()
	var failures := int(not intro_ok) + int(not departure_ok)
	print("SCENE_CLOCK_TESTS_COMPLETE checks=2 failures=%d" % failures)
	quit(0 if failures == 0 else 1)
