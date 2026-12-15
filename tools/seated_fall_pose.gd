extends RefCounted
## Offline, bounded leg placement for the clothed seated fall/recovery only.
## Keeps bone lengths, feet orientation and root X/Z from the original take.
static func apply(skeleton: Skeleton3D, mapping: Dictionary) -> void:
	var hips := skeleton.find_bone(mapping["hips"])
	var height := skeleton.get_bone_global_pose(hips).origin.y / skeleton.get_bone_global_rest(hips).origin.y
	var weight := 1.0-smoothstep(.45, .85, height)
	if weight <= 0.0: return
	var upper: Array[int] = []
	var lower: Array[int] = []
	var feet: Array[int] = []
	var rotations: Array[Quaternion] = []
	for side: String in ["left", "right"]:
		upper.append(skeleton.find_bone(mapping[side+"UpperLeg"]))
		lower.append(skeleton.find_bone(mapping[side+"LowerLeg"]))
		feet.append(skeleton.find_bone(mapping[side+"Foot"]))
		rotations.append(skeleton.get_bone_global_pose(feet[-1]).basis.get_rotation_quaternion())
	var axis := (skeleton.get_bone_global_pose(upper[0]).origin-skeleton.get_bone_global_pose(upper[1]).origin).normalized()
	var knee_center := (skeleton.get_bone_global_pose(lower[0]).origin+skeleton.get_bone_global_pose(lower[1]).origin)*.5
	var foot_center := (skeleton.get_bone_global_pose(feet[0]).origin+skeleton.get_bone_global_pose(feet[1]).origin)*.5
	var floor_y := minf(skeleton.get_bone_global_pose(feet[0]).origin.y, skeleton.get_bone_global_pose(feet[1]).origin.y)
	for side in range(2):
		var sign_side := 1.0 if side == 0 else -1.0
		var knee := skeleton.get_bone_global_pose(lower[side]).origin
		var desired := knee + axis*(sign_side*.06-(knee-knee_center).dot(axis))*weight
		_swing(skeleton, upper[side], lower[side], desired)
		var foot := skeleton.get_bone_global_pose(feet[side]).origin
		desired = foot + axis*(sign_side*.07-(foot-foot_center).dot(axis))*weight
		_swing(skeleton, lower[side], feet[side], desired)
		_set_global_rotation(skeleton, feet[side], rotations[side])
	var after_y := minf(skeleton.get_bone_global_pose(feet[0]).origin.y, skeleton.get_bone_global_pose(feet[1]).origin.y)
	var position := skeleton.get_bone_pose_position(hips)
	position.y += maxf(0.0, maxf(floor_y, .06*weight)-after_y)
	skeleton.set_bone_pose_position(hips, position)
	skeleton.force_update_all_bone_transforms()

static func _swing(skeleton: Skeleton3D, bone: int, end: int, desired: Vector3) -> void:
	var origin := skeleton.get_bone_global_pose(bone).origin
	var from := skeleton.get_bone_global_pose(end).origin-origin
	var to := desired-origin
	if minf(from.length(), to.length()) < .001: return
	var correction := Quaternion(from.normalized(), to.normalized())
	var angle := correction.get_angle()
	if angle > deg_to_rad(35.0): correction = Quaternion.IDENTITY.slerp(correction, deg_to_rad(35.0)/angle)
	_set_global_rotation(skeleton, bone, correction*skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion())

static func _set_global_rotation(skeleton: Skeleton3D, bone: int, rotation: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var frame := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, (frame.inverse()*rotation).normalized())
	skeleton.force_update_all_bone_transforms()
