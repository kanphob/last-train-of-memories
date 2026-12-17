extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ")+label)
	if not ok: failures += 1

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/lab_"+label+".png") == OK, "capture_"+label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	main._launch_lab()
	var lab := main.character_lab as CharacterLab
	await create_timer(.3).timeout
	_check(lab != null and not main.session.active and not main.menu.visible, "lab_is_local_and_opens_from_menu")
	_check(lab.roster.characters.size() == 4 and lab.archive.size() == 150, "four_characters_and_all_150_supplied_motions")
	_check(lab.character.definition.identity_id == &"custom_student_02", "new_obj_import_is_initial_lab_character")
	_check(lab.character.model.get_meta("source_body_sha256") == "0417c75e02b6809e4aa217d9abc15d4b9838801282a72f615c1a2b1b0d3cdbf6", "new_character_uses_the_new_body_source")
	_check(lab.character.model.find_children("*", "Skeleton3D", true, false).size() == 1 and not lab.character.is_fallback, "new_obj_has_one_real_rig")
	_check(lab.entries.size() > 180, "archive_and_all_game_ready_clips_available")
	var studio := lab.get_node("Studio")
	var camera := studio.get_node("Camera") as Camera3D
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	drag.relative.y = -72.0
	lab._unhandled_input(drag)
	await create_timer(0.05).timeout
	_check(camera.global_basis.z.y < -0.1 and camera.global_position.y >= studio.global_position.y + CharacterLab.CAMERA_FLOOR_CLEARANCE - 0.001, "right_drag_allows_a_ground_safe_low_angle")
	lab.distance = 1.0
	await create_timer(0.05).timeout
	_check(camera.global_basis.z.y < -0.25 and not camera.is_position_behind(CinematicCamera.actor_head(lab.character)), "zoom_retains_low_angle_and_face_framing")
	await _capture("low_angle")
	lab.start_motion_review()
	studio.review_age = 1.25
	await create_timer(0.05).timeout
	_check(lab.character.position.z < -0.2 and camera.global_basis.z.y < -0.25, "motion_review_uses_the_same_orbit_while_the_actor_moves")
	lab.stop_motion_review()
	lab.pitch = 0.12
	lab.distance = 3.6
	_check(lab.pose_picker.item_count == 83 and lab.character.face.imported_keys.size() == 12, "cute_pose_bank_and_ashauryn_morphs_are_available")
	lab.pose_picker.select(1)
	lab.pose_picker.item_selected.emit(1)
	await process_frame
	_check(lab.playback.entry.get("pose_id") == "01" and not lab.playback.playing and lab.playback.animation != null, "cute_pose_selection_holds_retargeted_rig")
	var pose_skeleton := lab.character.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var shoulder := pose_skeleton.find_bone(lab.character.model.get_meta("humanoid_bones")["rightUpperArm"])
	_check(pose_skeleton.get_bone_pose_rotation(shoulder).angle_to(pose_skeleton.get_bone_rest(shoulder).basis.get_rotation_quaternion()) > 0.2, "imported_pose_rotates_the_upper_arm")
	for item in range(lab.expression.item_count):
		if lab.expression.get_item_metadata(item) == "aa_gentle_smile":
			lab.expression.select(item)
			lab.expression.item_selected.emit(item)
			break
	await create_timer(0.4).timeout
	var matched_weight := false
	for binding: Dictionary in lab.character.face.bindings:
		if binding["channel"] == "aa_gentle_smile":
			var mesh := binding["mesh"] as MeshInstance3D
			matched_weight = absf(mesh.get_blend_shape_value(binding["index"]) - 0.3) < 0.02
	_check(matched_weight, "lab_expression_sets_real_blend_shape_at_default_weight")
	await _capture("vam_pose_and_expression")
	await _capture("new_student")
	lab.search.text = "Female Walk"
	lab.search.text_changed.emit(lab.search.text)
	_check(lab.visible_entries.size() == 1 and lab.motions.item_count == 1, "search_filters_actual_archive_list")
	lab.motions.item_selected.emit(0)
	await process_frame
	_check(lab.playback.playing and lab.playback.animation != null, "list_selection_plays_retargeted_animation")
	var skeleton := lab.character.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var left_leg := skeleton.find_bone(lab.character.model.get_meta("humanoid_bones")["leftUpperLeg"])
	lab.playback.seek(0.0)
	var leg_before := skeleton.get_bone_pose_rotation(left_leg)
	lab.playback.seek(.45)
	_check(leg_before.angle_to(skeleton.get_bone_pose_rotation(left_leg)) > .05, "archive_walk_actually_moves_the_new_rig")
	lab.playback.playing = false
	lab.timeline.value = .45
	_check(not lab.playback.playing and absf(lab.playback.time-.45) < .02, "timeline_scrubs_and_pauses")
	lab.playback.seek(.6)
	lab.speed.value = -1.0
	lab.playback.playing = true
	lab.playback.tick(.1)
	_check(absf(lab.playback.time-.5) < .01, "negative_speed_plays_backwards")
	lab.speed.value = 1.0
	lab.loop_button.button_pressed = false
	lab.playback.seek(lab.playback.animation.length-.01)
	lab.playback.playing = true
	lab.playback.tick(.1)
	_check(not lab.playback.playing and is_equal_approx(lab.playback.time, lab.playback.animation.length), "one_shot_stops_at_end")
	lab.loop_button.button_pressed = true
	lab.playback.playing = true
	lab.playback.tick(.1)
	_check(lab.playback.playing and lab.playback.time < .2, "loop_wraps_without_editing_source")
	lab.playback.playing = false
	lab.playback.seek(.4)
	for index in range(lab.roster.characters.size()):
		lab.avatar_picker.item_selected.emit(index)
		await process_frame
		_check(lab.character.definition == lab.roster.characters[index] and lab.character.model.find_children("*", "Skeleton3D", true, false).size() == 1, "switch_character_"+str(index)+"_cleans_previous_model")
		_check(lab.playback.entry["id"] == "Female Walk" and absf(lab.playback.time-.4) < .01 and not lab.playback.playing, "switch_keeps_selected_clip_and_paused_time_"+str(index))
		await _capture("avatar_"+str(index))
		var poses_ok := true
		for pose_id: String in VamPoseBank.entries():
			var preview := VamPoseBank.preview(pose_id, lab.character.model)
			poses_ok = poses_ok and preview != null and preview.get_track_count() >= 22
		_check(poses_ok, "all_82_cute_poses_compile_for_avatar_%d" % index)
	lab.search.text = ""
	lab.search.text_changed.emit(lab.search.text)
	lab.category.select(0); lab.category.item_selected.emit(0)
	var native: Dictionary
	for info: Dictionary in lab.entries:
		if info["id"] == "native:authored/FemaleWalk": native = info; break
	var source := lab.character.definition.authored_animations.get_animation("FemaleWalk")
	var before := source.loop_mode
	lab.playback.select(native)
	lab.loop_button.button_pressed = false
	_check(source.loop_mode == before and source.loop_mode == Animation.LOOP_LINEAR, "preview_does_not_mutate_shared_game_animation")
	lab.start_motion_review()
	_check(lab.motion_review, "existing_motion_and_hair_demo_remains_available")
	lab.stop_motion_review()
	_check(not lab.motion_review and lab.character.position.is_zero_approx(), "demo_stops_at_origin")
	lab.playback.rest()
	var rest_skeleton := lab.character.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var rest_ok := true
	for bone in range(rest_skeleton.get_bone_count()):
		rest_ok = rest_ok and rest_skeleton.get_bone_pose(bone).is_equal_approx(rest_skeleton.get_bone_rest(bone))
	_check(rest_ok and lab.playback.animation == null, "rest_pose_clears_previous_clip_rotations")
	lab.search.text = "no-such-clip"
	lab.search.text_changed.emit(lab.search.text)
	_check(lab.visible_entries.is_empty(), "empty_search_is_safe")
	main._close_lab()
	await process_frame
	_check(not is_instance_valid(main.character_lab) and main.menu.visible and not main.session.active, "back_cleans_lab_and_restores_menu")
	main.free()
	print("CHARACTER_LAB_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
