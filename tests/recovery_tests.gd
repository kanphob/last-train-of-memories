extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/recovery_"+label+".png") == OK, "capture_"+label)

func _hip_y(animation: Animation, time: float) -> float:
	for track in range(animation.get_track_count()):
		if animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			return animation.position_track_interpolate(track, time).y
	return -1.0

func _run() -> void:
	root.size = Vector2i(1280, 720)
	for file: String in ["res://assets/characters/male_student.tres", "res://assets/characters/female_student.tres", "res://assets/characters/custom_student/heroine_definition.tres"]:
		var definition := load(file) as CharacterDefinition
		var library := definition.authored_animations
		var fall := library.get_animation("FallForward")
		var rise := library.get_animation("GetUp")
		_check(library.get_animation_list().size() == 29, str(definition.identity_id)+"_retains_old_clips_and_adds_four")
		_check(is_equal_approx(fall.length, 1.4) and is_equal_approx(rise.length, 7.0) and fall.loop_mode == Animation.LOOP_NONE and rise.loop_mode == Animation.LOOP_NONE, "fall_and_getup_keep_natural_source_excerpt_durations")
		_check(_hip_y(fall, 0) > .5 and _hip_y(fall, fall.length) < .35 and _hip_y(fall, 0)-_hip_y(fall, fall.length) > .4, "fall_actually_lowers_hips_to_ground")
		_check(_hip_y(rise, 0) < .35 and _hip_y(rise, rise.length) > .7, "recovery_actually_rises_from_floor")
		_check(definition.event_animations.get("fall_forward") == "authored/FallForward" and definition.event_animations.has("look_behind") and definition.event_animations.has("shake_head"), "new_actions_bound_without_changing_locomotion_map")
	var world := TownSession.WORLD_SCENE.instantiate() as Node3D
	root.add_child(world)
	world.get_node("Classmate").hide()
	var stage := OpeningCutscene.STAGE.instantiate() as Scene03Sequence
	(stage.get_node("Female") as CharacterPresentation).definition = DebugContent.student()
	world.add_child(stage)
	stage.set_process(false)
	stage.play_intro()
	stage.set_process(false)
	stage.age = 8.7
	stage._intro(0.0)
	stage.male.animator.seek(1.4, true)
	stage.male.animator.pause()
	stage.female.animator.seek(stage.female.animator.current_animation_length, true)
	stage.female.animator.pause()
	stage.camera.make_current()
	await create_timer(.3).timeout
	var down := CinematicCamera.actor_head(stage.male).y
	_check(down > .08 and down < .65 and stage.male.current_action == &"fall_forward", "staged_fall_head_is_near_floor_with_true_skeletal_pose")
	_check(not stage.pearl.visible and stage.pearl.get_parent() == stage, "fall_does_not_attach_or_reveal_the_pearl")
	await _capture("fall")
	stage.age = 9.8
	stage._intro(0.0)
	# A paused pose inspection must not retain the previous clip's crossfade.
	stage.male.animator.play("authored/GetUp", 0.0)
	stage.male.animator.seek(3.5, true)
	stage.male.animator.advance(0.0)
	stage.male.animator.pause()
	await create_timer(.25).timeout
	var midway := CinematicCamera.actor_head(stage.male).y
	_check(midway > down+.1 and stage.male.current_action == &"get_up", "recovery_has_a_visible_intermediate_pose")
	await _capture("getup")
	stage.male.animator.seek(7.0, true)
	stage.male.animator.pause()
	await create_timer(.25).timeout
	_check(CinematicCamera.actor_head(stage.male).y > 1.35, "recovery_ends_standing_before_reactions")
	await _capture("standing")
	world.free()
	print("RECOVERY_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
