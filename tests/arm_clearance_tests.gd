extends SceneTree
var failures: int = 0
var native_passes: int = 0
var views: Array[CharacterPresentation] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for key: String in ["female", "male"]:
		var view := CharacterPresentation.new()
		view.definition = load("res://assets/characters/%s_student.tres" % key) as CharacterDefinition
		stage.add_child(view)
		views.append(view)
		var skeleton := view.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var modifier := skeleton.get_node("ArmClearance") as ArmClearance
		modifier.modification_processed.connect(func() -> void: native_passes += 1)
		var corrected: int = 0
		var finite: bool = true
		var bounded: bool = true
		var outward: bool = true
		var lengths: bool = true
		var clips: Dictionary[String, String] = view.definition.animation_names.duplicate()
		clips.merge(view.definition.event_animations)
		for state: String in clips:
			if state in CharacterPresentation.STATES:
				view.set_state(state)
			else:
				view.play_action(StringName(state))
			var animation := view.animator.get_animation(clips[state])
			for frame in range(61):
				skeleton.reset_bone_poses()
				view.animator.play(clips[state], 0.0)
				view.animator.seek(animation.length * float(frame) / 61.0, true)
				view.animator.advance(0.0)
				var hips := skeleton.get_bone_pose_position(skeleton.find_bone(modifier.bone_names["hips"]))
				var before: Array[Vector3] = []
				for side: String in ["left", "right"]:
					before.append(skeleton.get_bone_global_pose(skeleton.find_bone(modifier.bone_names[side + "LowerArm"])).origin)
				modifier._process_modification_with_delta(0.0)
				for side in range(2):
					var prefix: String = "left" if side == 0 else "right"
					var sign_side: float = 1.0 if side == 0 else -1.0
					var upper := skeleton.find_bone(modifier.bone_names[prefix + "UpperArm"])
					var lower := skeleton.find_bone(modifier.bone_names[prefix + "LowerArm"])
					var after := skeleton.get_bone_global_pose(lower).origin
					finite = finite and after.is_finite() and skeleton.get_bone_pose_rotation(upper).is_finite()
					bounded = bounded and modifier.last_angles[side] >= 0.0 and modifier.last_angles[side] <= ArmClearance.MAX_ANGLE + 0.0001
					lengths = lengths and skeleton.get_bone_pose_position(skeleton.find_bone(modifier.bone_names["hips"])).is_equal_approx(hips)
					lengths = lengths and is_equal_approx(skeleton.get_bone_global_pose(upper).origin.distance_to(after), skeleton.get_bone_rest(lower).origin.length())
					if modifier.last_angles[side] > 0.0:
						corrected += 1
						outward = outward and sign_side * (after.x - before[side].x) >= -0.001
		view.set_state("idle")
		_check(view.animator.current_animation == ("authored/FemaleIdle" if key == "female" else "authored/BreathingIdle"), key + "_authored_idle_selected")
		_check(corrected > 0, key + "_overlaps_corrected")
		_check(finite and bounded, key + "_bounded_finite_correction")
		_check(outward, key + "_elbows_move_outward")
		_check(lengths, key + "_no_stretch_or_root_motion")
		print(key, " corrected samples: ", corrected)
	await create_timer(0.1).timeout
	_check(native_passes > 0, "native_post_animation_modifier_runs")
	if DisplayServer.get_name() != "headless":
		_setup_render(stage)
		for motion: String in ["idle", "walk", "run", "interaction"]:
			for view: CharacterPresentation in views:
				view.set_state(motion)
			await create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://test-results/arms_%s.png" % motion) == OK, "capture_" + motion)
	stage.free()
	print("ARM_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)

func _setup_render(stage: Node3D) -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("a9bdc3")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_energy = 0.7
	stage.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, -155, 0)
	stage.add_child(light)
	for index in range(2):
		views[index].position.x = -0.48 if index == 0 else 0.48
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 1.0, -3.4)
	camera.fov = 35
	camera.look_at(Vector3(0, 0.95, 0))
	camera.current = true
