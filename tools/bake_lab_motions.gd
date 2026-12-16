extends "res://tools/bake_walk_animations.gd"
## One shared compact archive instead of 150 duplicated clips for each avatar.
const Motion = preload("res://src/lab/lab_motion.gd")
const OUT: String = "res://assets/animations/lab/"
const SAMPLE_RATE: float = 15.0

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT+"motions")
	var files: Array[String] = []
	_files(SOURCE_DIR, files)
	files.sort()
	var categories: Dictionary = {}
	for index_path: String in ["res://assets/animations/school_life_clips.json", "res://assets/animations/additional_clips.json"]:
		var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string(index_path))
		if entries is Array:
			for entry: Dictionary in entries: categories[str(entry.get("file", ""))] = entry
	var records: Array[Dictionary] = []
	for path: String in files:
		var source := (load(path) as PackedScene).instantiate() as Node3D
		root.add_child(source)
		var skeleton := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		assert(player.has_animation("mixamo_com"), path)
		var take := player.get_animation("mixamo_com")
		var motion := Motion.new()
		motion.source_id = path.trim_prefix(SOURCE_DIR).trim_suffix(".fbx")
		motion.label = path.get_file().get_basename()
		motion.source_sha256 = FileAccess.get_sha256(path)
		motion.duration = take.length
		motion.frame_count = maxi(2, ceili(take.length*SAMPLE_RATE)+1)
		var source_bones: Array[int] = []
		var rest: Array[Quaternion] = []
		var mapping := _mixamo_map()
		for human: String in mapping:
			var bone := skeleton.find_bone("mixamorig_"+mapping[human])
			if bone < 0: continue
			motion.human_names.append(human)
			source_bones.append(bone)
			rest.append(skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion().inverse())
		var hips := skeleton.find_bone("mixamorig_Hips")
		var rest_height := skeleton.get_bone_global_rest(hips).origin.y
		motion.samples.resize(motion.frame_count*motion.stride())
		player.play("mixamo_com")
		for frame in range(motion.frame_count):
			player.seek(take.length*frame/float(motion.frame_count-1), true)
			player.advance(0.0)
			skeleton.force_update_all_bone_transforms()
			for human in range(source_bones.size()):
				var delta := (skeleton.get_bone_global_pose(source_bones[human]).basis.get_rotation_quaternion()*rest[human]).normalized()
				var offset: int = frame*motion.stride()+human*8
				var values: Array[float] = [delta.x, delta.y, delta.z, delta.w]
				for component in range(4): motion.samples.encode_s16(offset+component*2, clampi(roundi(values[component]*32767.0), -32767, 32767))
			motion.samples.encode_float(frame*motion.stride()+motion.human_names.size()*8, skeleton.get_bone_pose_position(hips).y/rest_height)
		assert(motion.valid())
		var resource_path := OUT+"motions/"+motion.source_id.sha256_text().left(16)+".res"
		assert(ResourceSaver.save(motion, resource_path, ResourceSaver.FLAG_COMPRESS) == OK)
		var info: Dictionary = categories.get(path, {})
		records.append({"id": motion.source_id, "label": motion.label, "category": info.get("category", "Movement and dialogue"), "path": resource_path, "duration": take.length, "sha256": motion.source_sha256})
		print("LAB_BAKED ", motion.source_id, " ", motion.frame_count)
		source.free()
	var output := FileAccess.open(OUT+"catalog.json", FileAccess.WRITE)
	output.store_string(JSON.stringify({"version": 1, "sample_rate": SAMPLE_RATE, "clips": records}, "\t")+"\n")
	print("LAB_ARCHIVE_COMPLETE clips=", records.size())
	quit()

func _files(path: String, result: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(path):
		if file.get_extension().to_lower() == "fbx": result.append(path+file)
	for directory: String in DirAccess.get_directories_at(path): _files(path+directory+"/", result)
