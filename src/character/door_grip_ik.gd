class_name DoorGripIK
extends SkeletonModifier3D
## A two-bone solve after the existing arm modifier. The real hinge carries the target.
const REQUIRED: Array[String] = ["rightUpperArm", "rightLowerArm", "rightHand", "rightMiddleProximal"]

var target: Marker3D
var animator: AnimationPlayer
var joints: PackedInt32Array
var grip_error := INF
var grip_weight := 0.0

func bind(rig: Skeleton3D, humanoid: Dictionary, animation_player: AnimationPlayer) -> bool:
	for bone: String in REQUIRED:
		var index := rig.find_bone(String(humanoid.get(bone, "")))
		if index < 0:
			return false
		joints.append(index)
	animator = animation_player
	rig.add_child(self)
	return true

func _process_modification_with_delta(_delta: float) -> void:
	grip_weight = 0.0
	grip_error = INF
	if not is_instance_valid(target) or animator.current_animation != &"school_door/Push":
		return
	var time := animator.current_animation_position
	grip_weight = smoothstep(0.12, 0.33, time) * (1.0 - smoothstep(0.58, 0.77, time))
	if grip_weight < 0.001:
		return
	var rig := get_skeleton()
	var upper := joints[0]
	var lower := joints[1]
	var hand := joints[2]
	var shoulder := rig.get_bone_global_pose(upper).origin
	var elbow := rig.get_bone_global_pose(lower).origin
	var wrist_pose := rig.get_bone_global_pose(hand)
	var wrist := wrist_pose.origin
	var finger := rig.get_bone_global_pose(joints[3]).origin
	var palm_offset := (finger - wrist) * 0.64
	var knob := rig.to_local(target.global_position)
	var wrist_target := wrist.lerp(knob - palm_offset, grip_weight)
	var upper_length := shoulder.distance_to(elbow)
	var lower_length := elbow.distance_to(wrist)
	var axis := (wrist_target - shoulder).normalized()
	var reach := clampf(shoulder.distance_to(wrist_target), absf(upper_length - lower_length) + 0.001, upper_length + lower_length - 0.003)
	var projected := (upper_length * upper_length + reach * reach - lower_length * lower_length) / (2.0 * reach)
	var bend := (elbow - shoulder).slide(axis).normalized()
	if bend.length_squared() < 0.5:
		bend = Vector3.DOWN.slide(axis).normalized()
	if axis.is_zero_approx() or bend.is_zero_approx():
		return
	var elbow_goal := shoulder + axis * projected + bend * sqrt(maxf(0.0, upper_length * upper_length - projected * projected))
	_rotate_towards(rig, upper, elbow - shoulder, elbow_goal - shoulder)
	var new_elbow := rig.get_bone_global_pose(lower).origin
	var new_wrist := rig.get_bone_global_pose(hand).origin
	_rotate_towards(rig, lower, new_wrist - new_elbow, shoulder + axis * reach - new_elbow)
	var forearm := rig.get_bone_global_pose(lower).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(hand, (forearm.inverse() * wrist_pose.basis.get_rotation_quaternion()).normalized())
	grip_error = rig.to_global(rig.get_bone_global_pose(hand).origin + palm_offset).distance_to(target.global_position)

func _rotate_towards(rig: Skeleton3D, bone: int, current: Vector3, wanted: Vector3) -> void:
	var parent_rotation := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.get_rotation_quaternion()
	var original := rig.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var correction := Quaternion(current.normalized(), wanted.normalized())
	rig.set_bone_pose_rotation(bone, (parent_rotation.inverse() * correction * original).normalized())
