class_name ArmClearance
extends SkeletonModifier3D
## Cosmetic, bounded arm swing after animation and crossfades. Does not alter rigs,
## source clips, bone lengths, physics or network state. Envelope is approximate.
const MAX_ANGLE: float = PI / 6.0
var bone_names: Dictionary = {}
var margin: float = 0.018
var arm_radius: float = 0.035
var width_ratio: float = 0.85
var relax_degrees: float = 9.0
var last_angles: Vector2 = Vector2.ZERO

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var hips := _bone(skeleton, "hips")
	var left := _bone(skeleton, "leftUpperArm")
	var right := _bone(skeleton, "rightUpperArm")
	if mini(hips, mini(left, right)) < 0:
		return
	var hip_center := skeleton.get_bone_global_pose(hips).origin
	var left_shoulder := skeleton.get_bone_global_pose(left).origin
	var right_shoulder := skeleton.get_bone_global_pose(right).origin
	var chest_center := (left_shoulder + right_shoulder) * 0.5
	var axis_left := (left_shoulder - right_shoulder).normalized()
	var axis_up := (chest_center - hip_center).normalized()
	var axis_front := axis_left.cross(axis_up).normalized()
	var half_span := left_shoulder.distance_to(right_shoulder) * 0.5
	var body_height := chest_center.distance_to(hip_center)
	for side in range(2):
		var prefix: String = "left" if side == 0 else "right"
		var upper := _bone(skeleton, prefix + "UpperArm")
		var lower := _bone(skeleton, prefix + "LowerArm")
		var hand := _bone(skeleton, prefix + "Hand")
		if mini(upper, mini(lower, hand)) < 0:
			continue
		var shoulder := skeleton.get_bone_global_pose(upper).origin
		var elbow := skeleton.get_bone_global_pose(lower).origin
		var wrist := skeleton.get_bone_global_pose(hand).origin
		var points: Array[Vector3] = [shoulder.lerp(elbow, 0.6), elbow, elbow.lerp(wrist, 0.5), wrist]
		var sign_side: float = 1.0 if side == 0 else -1.0
		# Only relax arms that are hanging beside the torso. Raised arms and
		# gestures retain their authored motion. The existing torso envelope
		# still decides whether an inward candidate is safe.
		var length := shoulder.distance_to(elbow)
		var down := -((elbow - shoulder).dot(axis_up) / maxf(length, 0.001))
		var lateral := sign_side * (elbow - shoulder).dot(axis_left) / maxf(length, 0.001)
		var wrist_down := (shoulder - wrist).dot(axis_up)
		var relaxation := smoothstep(0.32, 0.72, down) * smoothstep(0.08, 0.28, lateral)
		if wrist_down < 0.04:
			relaxation = 0.0
		var start := -deg_to_rad(relax_degrees) * relaxation
		var chosen: float = 0.0
		for step in range(46):
			chosen = minf(MAX_ANGLE, start + deg_to_rad(float(step)))
			var rotation := Quaternion(axis_front, sign_side * chosen)
			var safe: bool = true
			for point: Vector3 in points:
				var corrected := shoulder + rotation * (point - shoulder)
				var height := (corrected - hip_center).dot(axis_up)
				if height < -0.2 or height > body_height - 0.035:
					continue
				var center := hip_center.lerp(chest_center, clampf(height / body_height, 0.0, 1.0))
				var depth := absf((corrected - center).dot(axis_front)) / (half_span * 0.7 + arm_radius)
				if depth >= 1.0:
					continue
				var required := half_span * width_ratio * sqrt(1.0 - depth * depth) + arm_radius + margin
				if sign_side * (corrected - center).dot(axis_left) < required - 0.001:
					safe = false
					break
			if safe:
				break
		last_angles[side] = chosen
		if absf(chosen) > 0.00001:
			var parent := skeleton.get_bone_parent(upper)
			var parent_rotation := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
			var pose_rotation := skeleton.get_bone_global_pose(upper).basis.get_rotation_quaternion()
			var corrected := Quaternion(axis_front, sign_side * chosen) * pose_rotation
			skeleton.set_bone_pose_rotation(upper, (parent_rotation.inverse() * corrected).normalized())

func _bone(skeleton: Skeleton3D, human: String) -> int:
	return skeleton.find_bone(str(bone_names.get(human, "")))
