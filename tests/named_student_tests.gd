extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ")+label)
	if not ok: failures += 1

func _capture(lab: CharacterLab, label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await create_timer(.25).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png("res://test-results/"+label+".png") == OK, "capture_"+label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var lab := load("res://scenes/characters/character_lab.tscn").instantiate() as CharacterLab
	root.add_child(lab)
	for index in [2, 3]:
		lab.select_character(index)
		await process_frame
		var actor := lab.character
		var name: String = "nanako" if index == 2 else "mengmeng"
		var base: String = actor.definition.resource_path.get_base_dir()+"/"
		var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"vam_source/manifest.json"))
		var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"build_report.json"))
		var package: String = "Dnaddr.Nanako_v2_P_26_6_30.1" if index == 2 else "Dnaddr.Mengmeng_P_25_5_26.1"
		_check(actor.definition.resource_path.get_file() == name+".tres" and actor.model.get_meta("character_name") == name, name+"_named_files_and_runtime")
		_check(manifest["packages"].has(package) and actor.model.get_meta("source_preset") == manifest["preset"], name+"_uses_selected_package_and_preset")
		var hashes := true
		for receipt: Dictionary in manifest["files"]:
			var relative: String = str(receipt["file"]).replace("\\", "/")
			if relative.begins_with("vam_source/") and not FileAccess.file_exists(base+relative): continue
			hashes = hashes and FileAccess.get_sha256(base+relative) == receipt["sha256"]
		_check(hashes, name+"_runtime_maps_and_available_source_receipts_match")
		var skeleton := actor.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_check(skeleton.get_bone_count() == 97 and actor.model.get_meta("humanoid_bones").size() == 54, name+"_rig_and_mapping_complete")
		var skin_ok := true
		var maps_ok := true
		var makeup := 0
		var face_from_own_source := false
		var face_native_highres := false
		var hair_tint := Color.BLACK
		var exposed_arm_vertices := 0
		for mesh: MeshInstance3D in actor.model.find_children("*", "MeshInstance3D", true, false):
			skin_ok = skin_ok and mesh.skin != null and mesh.get_node_or_null(mesh.skeleton) == skeleton
			for surface in range(mesh.mesh.get_surface_count()):
				var material := mesh.get_active_material(surface) as ShaderMaterial
				maps_ok = maps_ok and material != null and material.get_meta("source_preset") == manifest["preset"]
				if material == null: continue
				if material.resource_name.begins_with("Face-"):
					var image := material.get_shader_parameter("base_texture") as Texture2D
					face_from_own_source = image != null and image.resource_path == base+"textures/face_base.png"
					var makeup_image := material.get_shader_parameter("makeup_texture") as Texture2D
					face_native_highres = face_native_highres or (image != null and makeup_image != null and image.get_width() == 4096 and makeup_image.get_width() == 4096)
				if material.get_shader_parameter("use_makeup_texture") == true: makeup += 1
				if str(mesh.name) == "NewLooseHair": hair_tint = material.get_shader_parameter("hair_tip")
				for role: String in ["base", "normal", "makeup", "alpha", "specular", "gloss"]:
					if material.get_shader_parameter("use_"+role+"_texture") == true:
						var texture := material.get_shader_parameter(role+"_texture") as Texture2D
						var maximum := 4096 if texture != null and (texture.resource_path.ends_with("/face_base.png") or texture.resource_path.ends_with("/face_makeup.png")) else 2048
						maps_ok = maps_ok and texture != null and texture.get_width() <= maximum and texture.get_height() <= maximum
				var arrays := mesh.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				for vertex in range(vertices.size()):
					var total := 0.0
					for slot in range(4): total += weights[vertex*4+slot]
					skin_ok = skin_ok and absf(total-1.0) < .001
					if str(mesh.name).begins_with("StudentBody") and absf(vertices[vertex].x) > .46 and absf(vertices[vertex].x) < .62:
						exposed_arm_vertices += 1
		_check(skin_ok, name+"_meshes_bound_with_normalized_weights")
		_check(maps_ok and face_from_own_source and makeup == 3, name+"_own_skin_makeup_and_bounded_textures")
		_check(face_native_highres, name+"_native_face_and_makeup_use_source_4k")
		_check(hair_tint.v < .3 if index == 2 else hair_tint.r > hair_tint.g and hair_tint.r > .3, name+"_distinct_source_hair_color")
		_check(report["hair_guides_rebuilt"] >= 4 and actor.model.find_children("SpringHair", "SkeletonModifier3D", true, false).size() == 1, name+"_source_hair_and_native_springs")
		_check(actor.model.find_child("OriginalBra", true, false) != null and actor.model.find_child("OriginalUnderwear", true, false) != null, name+"_source_underlayers_bound_beneath_uniform")
		if index == 3:
			_check(actor.model.find_child("OriginalChoker", true, false) != null and report["eye_overlays"] == 2 and exposed_arm_vertices > 100, "mengmeng_appearance_outfit_and_exposed_forearms")
			_check(float(report["wardrobe_fit"]["waist_overlap_m"]) > .015, "mengmeng_original_blouse_hem_reaches_waistband")
			_check(float(report["wardrobe_fit"]["max_front_displacement_m"]) > .01 and float(report["wardrobe_fit"]["max_front_displacement_m"]) < .025 and not report["wardrobe_fit"]["body_changed"], "mengmeng_original_blouse_front_lift_is_bounded")
			_check(int(report["hair_physics"]["static_lobes"]) > 80 and int(report["hair_physics"]["moving_strands"]) > 650, "mengmeng_dense_guides_keep_spring_motion")
		lab.playback.rest()
		lab.yaw = 0.0; lab.distance = 3.6
		await _capture(lab, name+"_front")
		lab.distance = 1.15
		await _capture(lab, name+"_face")
		lab.yaw = 1.25; lab.distance = 2.0
		await _capture(lab, name+"_profile")
		if index == 2:
			lab.yaw = PI; lab.distance = 2.0
			await _capture(lab, "nanako_rear")
			lab.yaw = PI - .35; lab.distance = .75
			await _capture(lab, "nanako_hair_root")
		lab.search.text = "Female Walk"
		lab.search.text_changed.emit(lab.search.text)
		lab.motions.item_selected.emit(0)
		lab.playback.seek(.45); lab.playback.playing = false
		lab.yaw = -.4; lab.distance = 3.6
		await _capture(lab, name+"_walk")
	lab.free()
	print("NAMED_STUDENT_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
