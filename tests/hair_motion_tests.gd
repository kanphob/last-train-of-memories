extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _run() -> void:
	var scene := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(scene)
	scene.distance = 1.8; scene.yaw = 0.9
	scene.get_node("CanvasLayer/Help").hide()
	var spring := scene.character.model.find_child("SpringHair", true, false) as StudentSpringHair
	scene.start_motion_review()
	var peak_lag := 0.0
	for sample: Dictionary in [{"age":2.0,"state":"walk"},{"age":4.0,"state":"run"},{"age":5.5,"state":"jump"},{"age":6.7,"state":"idle"},{"age":8.0,"state":"run"},{"age":10.5,"state":"idle"}]:
		while scene.review_age < float(sample["age"]):
			await process_frame
		var label: String = str(sample["age"])+"_"+sample["state"]
		_check(scene.character.state == sample["state"], "demo_"+label)
		_check(spring.ready_state and spring.chains.size() == 11, "native_modifier_"+label)
		var finite := true
		for chain: HairChainSimulator in spring.chains:
			for point: Vector3 in chain.positions: finite = finite and point.is_finite()
			peak_lag = maxf(peak_lag, chain.positions[-1].distance_to(spring.last_frame*chain.rest[-1]))
		_check(finite, "finite_motion_"+label)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://test-results/hair_motion_"+label+".png") == OK,"capture_"+label)
	print("NATIVE_HAIR_PEAK_LAG=",peak_lag)
	_check(peak_lag > .015 and peak_lag < .8,"visible_bounded_secondary_motion")
	scene.review_age = 11.99
	scene._process(0.02)
	_check(scene.motion_review and is_zero_approx(scene.review_age), "demo_loops_with_physics_reset")
	scene.stop_motion_review()
	_check(scene.character.position.is_zero_approx() and scene.character.state == "idle", "demo_restores_origin_and_idle")
	var key := InputEventKey.new(); key.pressed = true; key.physical_keycode = KEY_F
	scene._unhandled_input(key)
	_check(not spring.simulation_enabled, "f_disables_physics")
	scene._unhandled_input(key)
	_check(spring.simulation_enabled, "f_reenables_physics")
	scene.start_motion_review()
	key.physical_keycode = KEY_3
	scene._unhandled_input(key)
	_check(not scene.motion_review and scene.character.state == "run", "manual_pose_selection_stops_demo")
	scene.free()
	print("HAIR_MOTION_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
