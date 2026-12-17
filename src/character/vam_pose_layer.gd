class_name VamPoseLayer
extends SkeletonModifier3D
## Soft shoulder and head acting on top of the existing dialogue animation.
const JOINTS: Array[String] = ["upperChest", "leftShoulder", "rightShoulder", "neck", "head"]
var mapping: Dictionary = {}
var offsets: Dictionary[int, Quaternion] = {}
var targets: Dictionary[int, Quaternion] = {}
var pose_id: String = ""

func select_pose(id: String) -> void:
	pose_id = id
	var skeleton := get_skeleton()
	var deltas := VamPoseBank.rotations(id)
	for human: String in JOINTS:
		var bone := skeleton.find_bone(mapping.get(human, ""))
		if bone < 0:
			continue
		var offset := Quaternion.IDENTITY
		if deltas.has(human):
			var parent := skeleton.get_bone_parent(bone)
			var parent_rest := skeleton.get_bone_global_rest(parent).basis.get_rotation_quaternion()
			var parent_delta := Quaternion.IDENTITY
			for parent_human: String in mapping:
				if mapping[parent_human] == skeleton.get_bone_name(parent):
					parent_delta = deltas.get(parent_human, Quaternion.IDENTITY)
					break
			var local := VamPoseBank.target_local_rotation(skeleton, bone, deltas[human], parent_delta * parent_rest)
			var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			offset = Quaternion.IDENTITY.slerp(rest.inverse() * local, 0.4)
		if not offsets.has(bone):
			offsets[bone] = Quaternion.IDENTITY
		targets[bone] = offset.normalized()

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var blend := 1.0 - exp(-12.0 * minf(delta, 0.1))
	for bone: int in offsets:
		var offset := offsets[bone].slerp(targets[bone], blend).normalized()
		offsets[bone] = offset
		skeleton.set_bone_pose_rotation(bone, (skeleton.get_bone_pose_rotation(bone) * offset).normalized())
