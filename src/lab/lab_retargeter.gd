class_name LabRetargeter
extends RefCounted
## Retarget one selected archive clip to the active actor, in-place, at runtime.
static func retarget(motion: LabMotion, model: Node3D) -> Animation:
	if not motion.valid() or not model.has_meta("humanoid_bones"): return null
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty(): return null
	var skeleton := skeletons[0] as Skeleton3D
	var mapping: Dictionary = model.get_meta("humanoid_bones")
	var source_indices: Dictionary[int, int] = {}
	var tracks: Dictionary[int, int] = {}
	var animation := Animation.new()
	animation.length = motion.duration
	for human in range(motion.human_names.size()):
		var key := motion.human_names[human]
		if not mapping.has(key): continue
		var bone := skeleton.find_bone(mapping[key])
		if bone < 0: continue
		source_indices[bone] = human
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("%s:%s" % [model.get_path_to(skeleton), skeleton.get_bone_name(bone)]))
		tracks[bone] = track
	var hips := skeleton.find_bone(mapping.get("hips", ""))
	if hips < 0: return null
	var hip_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(hip_track, NodePath("%s:%s" % [model.get_path_to(skeleton), skeleton.get_bone_name(hips)]))
	var global_rest: Array[Quaternion] = []
	for bone in range(skeleton.get_bone_count()): global_rest.append(skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion())
	for frame in range(motion.frame_count):
		var time := motion.duration*frame/float(motion.frame_count-1)
		var poses: Array[Quaternion] = []
		for bone in range(skeleton.get_bone_count()):
			var parent := skeleton.get_bone_parent(bone)
			var parent_pose := poses[parent] if parent >= 0 else Quaternion.IDENTITY
			var local := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			if source_indices.has(bone):
				var desired := motion.rotation_at(frame, source_indices[bone])*global_rest[bone]
				local = (parent_pose.inverse()*desired).normalized()
				animation.track_insert_key(tracks[bone], time, local)
			poses.append((parent_pose*local).normalized())
		var position := skeleton.get_bone_rest(hips).origin
		position.y += (motion.hip_ratio_at(frame)-1.0)*skeleton.get_bone_global_rest(hips).origin.y
		animation.track_insert_key(hip_track, time, position)
	animation.set_meta("source_id", motion.source_id)
	animation.set_meta("preview_sample_rate", 15)
	return animation
