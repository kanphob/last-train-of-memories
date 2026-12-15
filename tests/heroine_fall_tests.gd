extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _pose(actor: CharacterPresentation, clip: String, time: float) -> Skeleton3D:
	actor.animator.play("authored/"+clip, 0.0)
	actor.animator.seek(time, true)
	actor.animator.advance(0.0)
	actor.animator.pause()
	var skeleton := actor.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	return skeleton

func _point(skeleton: Skeleton3D, mapping: Dictionary, human: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(mapping[human])).origin

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/heroine_fall_"+label+".png") == OK, "capture_"+label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world := TownSession.WORLD_SCENE.instantiate() as Node3D
	root.add_child(world)
	world.get_node("Classmate").hide()
	for file: String in ["res://assets/characters/female_student.tres", DebugContent.STUDENT_PATH]:
		var definition := load(file) as CharacterDefinition
		var stage := OpeningCutscene.STAGE.instantiate() as Scene03Sequence
		(stage.get_node("Female") as CharacterPresentation).definition = definition
		world.add_child(stage)
		stage.set_process(false)
		stage.play_intro()
		stage.set_process(false)
		stage.age = 8.7
		stage._intro(0.0)
		var actor := stage.female
		var mapping: Dictionary = actor.model.get_meta("humanoid_bones")
		var fall := definition.authored_animations.get_animation("FallSeated")
		var rise := definition.authored_animations.get_animation("SeatedGetUp")
		_check(is_equal_approx(fall.length, 1.05) and fall.loop_mode == Animation.LOOP_NONE and is_equal_approx(rise.length, 2.45), "seated_fall_and_rise_use_authored_one_shot_excerpts")
		_check(actor.current_action == &"fall_seated" and stage.male.current_action == &"fall_forward", "both_characters_fall_using_separate_actions")
		var narrow := true
		var finite := true
		var peak := 0.0
		var peak_at := ""
		var low_samples := 0
		for clip: String in ["FallSeated", "SeatedGetUp"]:
			var animation := definition.authored_animations.get_animation(clip)
			for sample in range(31):
				var skeleton := _pose(actor, clip, animation.length*sample/30.0)
				var hips := skeleton.find_bone(mapping["hips"])
				var hip_height := _point(skeleton, mapping, "hips").y
				if hip_height/skeleton.get_bone_global_rest(hips).origin.y < .45:
					var axis := (_point(skeleton, mapping, "leftUpperLeg")-_point(skeleton, mapping, "rightUpperLeg")).normalized()
					var span := absf((_point(skeleton, mapping, "leftLowerLeg")-_point(skeleton, mapping, "rightLowerLeg")).dot(axis))
					if span > peak:
						peak = span
						peak_at = clip+" at "+str(animation.length*sample/30.0)
					narrow = narrow and span < .18
					low_samples += 1
				for bone in range(skeleton.get_bone_count()): finite = finite and skeleton.get_bone_global_pose(bone).is_finite()
		print("SEATED_KNEE_PEAK ", definition.identity_id, "=", peak, " low_samples=", low_samples, " ", peak_at)
		_check(low_samples > 10 and narrow, "low_seated_poses_keep_knees_close")
		_check(finite, "all_fall_and_rise_poses_are_finite")
		_pose(actor, "FallSeated", fall.length)
		_pose(stage.male, "FallForward", 1.4)
		var head_down := CinematicCamera.actor_head(actor).y
		_check(head_down > .3 and head_down < 1.05, "heroine_really_lands_on_the_floor_without_lying_flat")
		stage.camera.frame(&"seated_review", actor.position+Vector3(2.4, 2.0, 3.2), actor.position+Vector3(0, .55, 0), 40, true)
		stage.camera.make_current()
		_check(stage.camera.global_position.y > CinematicCamera.actor_head(actor).y+.6, "landing_is_framed_from_above")
		await _capture(str(definition.identity_id)+"_seated")
		stage.age = 14.5
		stage._intro(0.0)
		_check(actor.current_action == &"seated_get_up", "heroine_starts_seated_recovery_at_own_cue")
		_pose(actor, "SeatedGetUp", rise.length)
		_pose(stage.male, "GetUp", 7.0)
		_check(CinematicCamera.actor_head(actor).y > head_down+.45, "heroine_stands_before_dialogue_reactions")
		_check(not stage.pearl.visible and stage.pearl.get_parent() == stage, "heroine_fall_does_not_reveal_or_attach_pearl")
		await _capture(str(definition.identity_id)+"_standing")
		stage.free()
	world.free()
	print("HEROINE_FALL_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
