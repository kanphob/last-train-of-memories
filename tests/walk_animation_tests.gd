extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _run() -> void:
	for avatar: String in ["female", "male"]:
		var view := CharacterPresentation.new()
		view.definition = load("res://assets/characters/%s_student.tres" % avatar) as CharacterDefinition
		root.add_child(view)
		var library := view.definition.authored_animations
		_check(library.get_animation_list().size() == 29, avatar + "_original_clips_plus_four_recovery_motions")
		for name: StringName in library.get_animation_list():
			var animation := library.get_animation(name)
			_check(animation.get_meta("source_take", "") == "mixamo_com" and animation.get_track_count() == 53, avatar + "_motion_take_" + str(name))
			var safe: bool = true
			for track in range(animation.get_track_count()):
				var path := animation.track_get_path(track)
				safe = safe and view.model.has_node(NodePath(str(path).get_slice(":", 0)))
				if animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
					var first: Vector3 = animation.track_get_key_value(track, 0)
					for key in range(animation.track_get_key_count(track)):
						var value: Vector3 = animation.track_get_key_value(track, key)
						safe = safe and value.is_finite() and is_equal_approx(value.x, first.x) and is_equal_approx(value.z, first.z)
						if animation.get_meta("vertical_root_removed", false):
							safe = safe and is_equal_approx(value.y, first.y)
				elif animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
					for key in range(animation.track_get_key_count(track)):
						var value: Quaternion = animation.track_get_key_value(track, key)
						safe = safe and value.is_finite() and is_equal_approx(value.length(), 1.0)
				else:
					safe = false
			_check(safe, avatar + "_safe_bone_only_in_place_" + str(name))
		view.set_state("walk")
		view.animator.advance(0.15)
		_check(view.animator.current_animation == ("authored/FemaleWalk" if avatar == "female" else "authored/StandardWalk"), avatar + "_authored_walk_selected")
		var skeleton := view.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var leg := skeleton.find_bone("J_Bip_L_UpperLeg")
		var before := skeleton.get_bone_pose_rotation(leg)
		view.animator.advance(0.35)
		_check(before.angle_to(skeleton.get_bone_pose_rotation(leg)) > 0.1, avatar + "_leg_actually_moves")
		view.set_state("run")
		view.animator.advance(0.15)
		_check(view.animator.current_animation == "authored/Running", avatar + "_authored_run_selected")
		var running := view.animator.get_animation("authored/Running")
		_check(running.loop_mode == Animation.LOOP_LINEAR and absf(running.length - 0.833333) < 0.01, avatar + "_running_loop_duration")
		var running_pose := skeleton.get_bone_pose_rotation(leg)
		view.animator.advance(0.2)
		_check(running_pose.angle_to(skeleton.get_bone_pose_rotation(leg)) > 0.1, avatar + "_running_leg_motion")
		for state: String in ["jump", "jump_run", "crouch_idle", "crouch_walk", "talk"]:
			view.set_state(state)
			var animation := view.animator.get_animation(view.definition.animation_names[state])
			_check(view.animator.current_animation == view.definition.animation_names[state] and animation.loop_mode == (Animation.LOOP_LINEAR if state in CharacterPresentation.LOOPING_STATES else Animation.LOOP_NONE), avatar + "_action_" + state)
			if state.begins_with("jump"):
				_check(animation.get_meta("vertical_root_removed", false) and absf(animation.length - 0.666667) < 0.001, avatar + "_physics_flight_" + state)
		view.set_state("idle")
		for action: StringName in view.definition.event_animations:
			_check(view.play_action(action) and view.current_action == action, avatar + "_scripted_action_" + str(action))
			var clip := view.animator.get_animation(view.definition.event_animations[str(action)])
			_check(clip.loop_mode == (Animation.LOOP_LINEAR if action == &"carry_books" else Animation.LOOP_NONE), avatar + "_action_loop_" + str(action))
			view.animator.advance(0.12)
			view.set_state("idle")
			_check(view.current_action.is_empty() and view.animator.current_animation == view.definition.animation_names["idle"], avatar + "_action_returns_to_same_idle_" + str(action))
		_check(not view.play_action(&"unmapped_case"), avatar + "_unmapped_action_is_safe")
		view.play_action(&"kneel_down")
		view.animator.advance(1.0)
		_check(view.play_action(&"kneel_down", -1.0, true), avatar + "_reverse_kneel_starts")
		view.animator.advance(0.1)
		var reverse_before := view.animator.current_animation_position
		view.animator.advance(0.2)
		_check(view.animator.current_animation_position < reverse_before, avatar + "_reverse_kneel_advances_backwards")
		_check(not view.play_action(&"pickup", 0.0) and not view.play_action(&"pickup", NAN), avatar + "_invalid_action_speed_rejected")
		view.free()
	print("WALK_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
