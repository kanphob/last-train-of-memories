extends SceneTree
## Reproducible offline bake. Run after the editor imports the FBX and VRM files.
const SOURCE_DIR: String = "res://assets/animations/source/"
const CLIPS: Dictionary[String, String] = {
	"FemaleWalk": "Female Walk", "StandardWalk": "Standard Walk",
	"WalkStart": "Female Start Walking", "WalkStop": "Female Stop Walking",
	"WalkStopAndStart": "Female Stop And Start Walking",
	"WalkBriefcase": "Walk With Briefcase", "WalkCrouched": "Crouched Walking",
	"FemaleIdle": "Female-Idle", "BreathingIdle": "Breathing Idle", "Running": "Running",
	"JumpIdle": "Jump-Idle", "JumpRun": "Jump-Run", "CrouchIdle": "Crouching Idle",
	"Sneak": "Sneaking Forward", "TalkMale": "Talking", "TalkFemale": "Talking (2)",
	"BumpBack": "school_life/Stumble Backwards", "Pickup": "school_life/Picking Up",
	"CarryBooks": "school_life/Carrying", "LookAround": "school_life/Look Around",
	"RubShoulder": "school_life/Shoulder Rubbing", "Acknowledge": "school_life/Acknowledging",
	"Dismiss": "school_life/Dismissing Gesture", "KneelDown": "school_life/Kneeling Down",
	"ReachOut": "school_life/Reaching Out"
}
# Airborne excerpts only: preparation/recovery are not played on top of flight.
# Physics owns all jump translation; map these poses to 6 m/s / 18 m/s² flight.
const JUMP_WINDOWS: Dictionary[String, Vector2] = {
	"JumpIdle": Vector2(0.48, 1.14), "JumpRun": Vector2(0.0, 0.667)
}
const ACTION_WINDOWS: Dictionary[String, Vector2] = {
	"BumpBack": Vector2(0.12, 0.72), "Pickup": Vector2(0.5, 5.2)
}
const ACTION_LENGTHS: Dictionary[String, float] = {"BumpBack": 1.2, "Pickup": 4.7}
const ONCE_CLIPS: Array[String] = ["WalkStart", "WalkStop", "WalkStopAndStart", "JumpIdle", "JumpRun", "BumpBack", "Pickup", "LookAround", "RubShoulder", "Acknowledge", "Dismiss", "KneelDown", "ReachOut"]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for avatar: String in ["female", "male"]:
		var definition := load("res://assets/characters/%s_student.tres" % avatar) as CharacterDefinition
		var target := definition.gameplay_model.instantiate() as Node3D
		root.add_child(target)
		var target_skeleton := target.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var target_map: Dictionary = target.get_meta("humanoid_bones")
		var library := AnimationLibrary.new()
		for clip: String in CLIPS:
			var source := load(SOURCE_DIR + CLIPS[clip] + ".fbx").instantiate() as Node3D
			root.add_child(source)
			var skeleton := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			if not player.has_animation("mixamo_com"):
				push_error("Missing motion take: " + CLIPS[clip])
				quit(1)
				return
			var source_animation := player.get_animation("mixamo_com")
			var animation := _bake(target, target_skeleton, target_map, skeleton, player, source_animation, clip)
			animation.loop_mode = Animation.LOOP_NONE if clip in ONCE_CLIPS else Animation.LOOP_LINEAR
			animation.set_meta("source_file", SOURCE_DIR + CLIPS[clip] + ".fbx")
			animation.set_meta("source_take", "mixamo_com")
			animation.set_meta("retargeted", true)
			library.add_animation(clip, animation)
			print("BAKED %s %s %.3fs %d tracks" % [avatar, clip, animation.length, animation.get_track_count()])
			source.free()
		var error := ResourceSaver.save(library, "res://assets/animations/%s_walks.res" % avatar, ResourceSaver.FLAG_COMPRESS)
		target.free()
		if error != OK:
			quit(1)
			return
	quit()

func _bake(target: Node3D, target_skeleton: Skeleton3D, target_map: Dictionary, source: Skeleton3D, player: AnimationPlayer, source_animation: Animation, clip: String) -> Animation:
	var mapping := _mixamo_map()
	var pairs: Dictionary[int, int] = {}
	var tracks: Dictionary[int, int] = {}
	var animation := Animation.new()
	animation.length = source_animation.length
	var jump_clip := JUMP_WINDOWS.has(clip)
	var window := JUMP_WINDOWS.get(clip, Vector2(0.0, source_animation.length)) as Vector2
	if ACTION_WINDOWS.has(clip):
		window = ACTION_WINDOWS[clip]
		animation.length = ACTION_LENGTHS[clip]
		animation.set_meta("source_window", window)
		animation.set_meta("source_duration", source_animation.length)
	if jump_clip:
		animation.length = 2.0 * TownPlayer.JUMP_SPEED / TownPlayer.GRAVITY
		animation.set_meta("source_window", window)
		animation.set_meta("vertical_root_removed", true)
	for human: String in target_map:
		var source_bone := source.find_bone("mixamorig_" + str(mapping.get(human, "")))
		if source_bone < 0:
			continue
		var target_bone := target_skeleton.find_bone(target_map[human])
		pairs[target_bone] = source_bone
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("%s:%s" % [target.get_path_to(target_skeleton), target_map[human]]))
		tracks[target_bone] = track
	var hips: int = target_skeleton.find_bone(target_map["hips"])
	var source_hips: int = pairs[hips]
	var height_ratio := target_skeleton.get_bone_global_rest(hips).origin.y / source.get_bone_global_rest(source_hips).origin.y
	var hip_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(hip_track, NodePath("%s:%s" % [target.get_path_to(target_skeleton), target_map["hips"]]))
	var frames := ceili(animation.length * 30.0)
	player.play("mixamo_com")
	for frame in range(frames + 1):
		var time := minf(animation.length, frame / 30.0)
		var source_time := lerpf(window.x, window.y, time / animation.length)
		player.seek(source_time, true)
		player.advance(0.0)
		source.force_update_all_bone_transforms()
		# Convert global rest-relative rotations, then solve target local rotations
		# parent-first. Preserve the target's bone lengths and additional bones.
		var poses: Array[Quaternion] = []
		for bone in range(target_skeleton.get_bone_count()):
			var rest := target_skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var parent := target_skeleton.get_bone_parent(bone)
			var parent_pose := Quaternion.IDENTITY if parent < 0 else poses[parent]
			var local := rest
			if pairs.has(bone):
				var source_bone: int = pairs[bone]
				var delta := source.get_bone_global_pose(source_bone).basis.get_rotation_quaternion() * source.get_bone_global_rest(source_bone).basis.get_rotation_quaternion().inverse()
				var desired := delta * target_skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
				local = (parent_pose.inverse() * desired).normalized()
				animation.track_insert_key(tracks[bone], time, local)
			poses.append((parent_pose * local).normalized())
		var position := target_skeleton.get_bone_rest(hips).origin
		if not jump_clip:
			position.y += (source.get_bone_pose_position(source_hips).y - source.get_bone_rest(source_hips).origin.y) * height_ratio
		# X/Z travel is intentionally omitted: CharacterBody3D owns world motion.
		animation.track_insert_key(hip_track, time, position)
	return animation

func _mixamo_map() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {"hips": "Hips", "spine": "Spine", "chest": "Spine1", "upperChest": "Spine2", "neck": "Neck", "head": "Head"}
	for side: String in ["left", "right"]:
		var prefix := side.capitalize()
		for pair: Array in [["Shoulder", "Shoulder"], ["UpperArm", "Arm"], ["LowerArm", "ForeArm"], ["Hand", "Hand"], ["UpperLeg", "UpLeg"], ["LowerLeg", "Leg"], ["Foot", "Foot"], ["Toes", "ToeBase"]]:
			result[side + pair[0]] = prefix + pair[1]
		for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			var segments: Array = ["Proximal", "Intermediate", "Distal"] if finger != "Thumb" else ["Metacarpal", "Proximal", "Distal"]
			for index in range(3):
				result[side + finger + segments[index]] = prefix + "Hand" + ("Pinky" if finger == "Little" else finger) + str(index + 1)
	return result
