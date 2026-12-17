class_name VamPoseBank
extends RefCounted
## Converted skeletal poses in humanoid rest space. Source constraints are offline only.
const PATH := "res://assets/animations/vam_performance/cute_poses.json"
static var _poses: Dictionary = {}

static func entries() -> Dictionary:
	if _poses.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			_poses = data
	return _poses

static func rotations(pose_id: String) -> Dictionary[String, Quaternion]:
	var record: Dictionary = entries().get(pose_id, {})
	var result: Dictionary[String, Quaternion] = {}
	for human: String in record.get("rotations", {}):
		var q: Array = record["rotations"][human]
		result[human] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
	return result

static func target_local_rotation(skeleton: Skeleton3D, bone: int, delta: Quaternion, parent_target: Quaternion) -> Quaternion:
	var rest_global := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	return (parent_target.inverse() * delta * rest_global).normalized()

static func preview(pose_id: String, model: Node3D) -> Animation:
	var deltas := rotations(pose_id)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if deltas.is_empty() or skeletons.is_empty() or not model.has_meta("humanoid_bones"):
		return null
	var skeleton := skeletons[0] as Skeleton3D
	var mapping: Dictionary = model.get_meta("humanoid_bones")
	var hips := skeleton.find_bone(mapping.get("hips", ""))
	if hips < 0:
		return null
	var rotations_by_index: Dictionary[int, Quaternion] = {}
	for human: String in deltas:
		var index := skeleton.find_bone(mapping.get(human, ""))
		if index >= 0:
			rotations_by_index[index] = deltas[human]
	var pose := Animation.new()
	pose.length = 1.0
	pose.set_meta("source_id", "Luminestrial.CutePosePack.3/Preset_Pose " + pose_id)
	var skeleton_path := model.get_path_to(skeleton)
	var globals: Array[Transform3D] = []
	var floor_y := INF
	for bone in range(skeleton.get_bone_count()):
		var parent := skeleton.get_bone_parent(bone)
		var parent_pose := globals[parent] if parent >= 0 else Transform3D.IDENTITY
		var rest := skeleton.get_bone_rest(bone)
		var delta := rotations_by_index.get(bone, Quaternion.IDENTITY) as Quaternion
		var local := rest.basis.get_rotation_quaternion()
		if rotations_by_index.has(bone):
			local = target_local_rotation(skeleton, bone, delta, parent_pose.basis.get_rotation_quaternion())
		var global_pose := parent_pose * Transform3D(Basis(local), rest.origin)
		globals.append(global_pose)
		# A track on every joint resets any earlier animation, including fingers.
		var track := pose.add_track(Animation.TYPE_ROTATION_3D)
		pose.track_set_path(track, NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(bone)]))
		pose.rotation_track_insert_key(track, 0.0, local)
		pose.rotation_track_insert_key(track, pose.length, local)
		if bone == hips or mapping.get("leftToes") == skeleton.get_bone_name(bone) or mapping.get("rightToes") == skeleton.get_bone_name(bone) or mapping.get("leftHand") == skeleton.get_bone_name(bone) or mapping.get("rightHand") == skeleton.get_bone_name(bone):
			floor_y = minf(floor_y, global_pose.origin.y)
	var hip_track := pose.add_track(Animation.TYPE_POSITION_3D)
	pose.track_set_path(hip_track, NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(hips)]))
	var position := skeleton.get_bone_rest(hips).origin
	var hip_adjustment := (float(entries()[pose_id]["hip_ratio"]) - 1.0) * globals[hips].origin.y
	# Use the source hip height, then keep a retargeted visible contact above the floor.
	var parent := skeleton.get_bone_parent(hips)
	var parent_basis := globals[parent].basis if parent >= 0 else Basis.IDENTITY
	if is_finite(floor_y) and floor_y + hip_adjustment < 0.035:
		hip_adjustment = 0.035 - floor_y
	position += parent_basis.inverse() * (Vector3.UP * hip_adjustment)
	pose.position_track_insert_key(hip_track, 0.0, position)
	pose.position_track_insert_key(hip_track, pose.length, position)
	return pose
