@tool
extends RefCounted
## Original temporary skeletal clips for VRM avatars without motion assets.
## No IK or production retargeting; authored in-place animation should replace these.
const BONES: Array[String] = ["hips", "spine", "head", "leftUpperArm", "rightUpperArm", "leftLowerArm", "rightLowerArm", "leftUpperLeg", "rightUpperLeg", "leftLowerLeg", "rightLowerLeg", "leftFoot", "rightFoot"]

static func add_library(scene: Node3D, skeleton: Skeleton3D, bone_names: Dictionary[String, String]) -> void:
	var player := AnimationPlayer.new()
	player.name = "GameplayAnimation"
	scene.add_child(player)
	player.owner = scene
	var library := AnimationLibrary.new()
	for motion: String in ["Idle", "Walk", "Run", "Jump", "Interact"]:
		var animation := Animation.new()
		animation.length = 1.8 if motion == "Idle" else (0.55 if motion == "Run" else 0.9)
		animation.loop_mode = Animation.LOOP_LINEAR if motion in ["Idle", "Walk", "Run"] else Animation.LOOP_NONE
		for human_name: String in BONES:
			if not bone_names.has(human_name):
				continue
			var bone_name: String = bone_names[human_name]
			var bone := skeleton.find_bone(bone_name)
			var rest := skeleton.get_bone_rest(bone)
			var global_basis := skeleton.get_bone_global_rest(bone).basis.orthonormalized()
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, NodePath("%s:%s" % [scene.get_path_to(skeleton), bone_name]))
			for frame in range(17):
				var phase := float(frame) / 16.0
				var swing := sin(phase * TAU)
				var forward: float = 0.0
				var drop: float = 0.0
				var side: float = 1.0 if human_name.begins_with("left") else -1.0
				if human_name.ends_with("UpperArm"):
					drop = -side * 1.28
				if motion in ["Walk", "Run"]:
					var amplitude: float = 0.42 if motion == "Walk" else 0.70
					if human_name.ends_with("UpperLeg"):
						forward = swing * side * amplitude
					elif human_name.ends_with("LowerLeg"):
						forward = maxf(0.0, -swing * side) * amplitude * 1.5
					elif human_name.ends_with("UpperArm"):
						forward = -swing * side * amplitude * 0.7
					elif human_name == "spine" and motion == "Run":
						forward = 0.12
				elif motion == "Jump":
					if human_name.ends_with("LowerLeg"):
						forward = sin(phase * PI) * 0.55
					elif human_name.ends_with("UpperArm"):
						drop *= 0.7
				elif motion == "Interact":
					if human_name == "head":
						forward = sin(phase * PI) * 0.18
					elif human_name == "rightUpperArm":
						forward = -sin(phase * PI) * 0.75
				elif human_name == "spine":
					forward = swing * 0.012
				var world_rotation := Quaternion(Vector3.RIGHT, forward) * Quaternion(Vector3.BACK, drop)
				var rest_global := global_basis.get_rotation_quaternion()
				var local_delta := rest_global.inverse() * world_rotation * rest_global
				animation.track_insert_key(track, animation.length * phase, rest.basis.get_rotation_quaternion() * local_delta)
		library.add_animation(motion, animation)
	player.add_animation_library("", library)
