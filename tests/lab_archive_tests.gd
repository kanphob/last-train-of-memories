extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ")+label)
	if not ok: failures += 1

func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/lab/catalog.json"))
	var clips: Array = data["clips"]
	_check(clips.size() == 150, "all_150_source_takes_are_in_archive")
	var source_ids: Dictionary = {}
	var motions: Array[LabMotion] = []
	var valid := true
	for record: Dictionary in clips:
		var motion := load(record["path"]) as LabMotion
		valid = valid and motion != null and motion.valid() and motion.source_sha256 == record["sha256"] and not source_ids.has(motion.source_id)
		source_ids[motion.source_id] = true
		for frame in [0, motion.frame_count/2, motion.frame_count-1]:
			valid = valid and is_finite(motion.hip_ratio_at(frame))
			for human in range(motion.human_names.size()):
				var q := motion.rotation_at(frame, human)
				valid = valid and q.is_finite() and absf(q.length()-1.0) < .0001
		motions.append(motion)
	_check(valid, "every_archive_payload_has_valid_bounds_unit_rotations_and_unique_source")
	var roster := load("res://assets/characters/lab_roster.tres") as CharacterRoster
	var compiled := 0
	for definition: CharacterDefinition in roster.characters:
		var actor := CharacterPresentation.new()
		actor.definition = definition
		root.add_child(actor)
		actor.set_process(false)
		actor.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var library := AnimationLibrary.new()
		actor.animator.add_animation_library("audit", library)
		var skeleton := actor.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var safe := true
		for motion: LabMotion in motions:
			var animation := LabRetargeter.retarget(motion, actor.model)
			safe = safe and animation != null and animation.get_track_count() >= 23
			for track in range(animation.get_track_count()):
				if animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
					var first: Vector3 = animation.track_get_key_value(track, 0)
					for key in range(animation.track_get_key_count(track)):
						var p: Vector3 = animation.track_get_key_value(track, key)
						safe = safe and p.is_finite() and is_equal_approx(p.x, first.x) and is_equal_approx(p.z, first.z)
			actor.animator.stop()
			if library.has_animation("motion"): library.remove_animation("motion")
			library.add_animation("motion", animation)
			actor.animator.play("audit/motion", 0.0)
			for time: float in [0.0, animation.length*.5, animation.length]:
				actor.animator.seek(time, true); actor.animator.advance(0.0)
				skeleton.force_update_all_bone_transforms()
				for bone in range(skeleton.get_bone_count()): safe = safe and skeleton.get_bone_global_pose(bone).is_finite()
			compiled += 1
		_check(safe, str(definition.identity_id)+"_all_150_retargeted_clips_have_finite_in_place_poses")
		print("LAB_TARGET_REVIEWED ", definition.identity_id, " total=", compiled)
		actor.free()
	_check(compiled == 600, "all_four_characters_x_150_motions_compiled_and_sampled")
	print("LAB_ARCHIVE_TESTS_COMPLETE checks=%d failures=%d retargets=%d" % [checks, failures, compiled])
	quit(0 if failures == 0 else 1)
