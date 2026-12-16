extends SceneTree
const DEFINITION: String = "res://assets/characters/custom_student/nanako.tres"
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var view := CharacterPresentation.new()
	view.definition = load(DEFINITION)
	stage.add_child(view)
	_check(not view.is_fallback and view.missing_states.is_empty(), "rigged_model_and_all_states")
	var skeleton := view.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_check(skeleton.get_bone_count() >= 54 and view.model.get_meta("rig_ready", false), "real_skeleton_and_rig_metadata")
	_check(view.model.get_meta("humanoid_bones", {}).size() == 54, "all_humanoid_mappings")
	var independent: bool = view.model.get_meta("independent_rig", false) == true
	for bone in range(skeleton.get_bone_count()):
		independent = independent and str(skeleton.get_bone_name(bone)).begins_with("Student_")
	var build: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/custom_student/build_report.json"))
	_check(independent and skeleton.get_bone_count() == int(build["bones"]), "new_armature_has_no_donor_vrm_bones")
	_check(view.definition.authored_animations.get_animation_list().size() == 31, "twenty_five_original_motions_plus_six_recovery_clips")
	var vertices: int = 0
	var invalid: int = 0
	var makeup_materials: Array[ShaderMaterial] = []
	var normal_materials: Array[ShaderMaterial] = []
	var normal_levels: Array[float] = []
	var eye_layers: Array[MeshInstance3D] = []
	var stockings: MeshInstance3D
	var pbr_maps: int = 0
	var oversized: int = 0
	var originals: Array[String] = []
	var brown_irises: int = 0
	for node: Node in view.model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if str(node.name) == "OriginalStockings":
			stockings = mesh
		if str(node.name).begins_with("OriginalEye"):
			eye_layers.append(mesh)
		if str(node.name).begins_with("Original"):
			originals.append(str(node.name))
		if str(node.name) == "NewGuideHair":
			var bounds := mesh.mesh.get_aabb()
			_check(bounds.end.y < 1.91 and bounds.position.y > 1.25, "new_hair_has_no_flying_or_non_scalp_strands")
		_check(mesh.skin != null and mesh.get_node_or_null(mesh.skeleton) == skeleton, str(node.name) + "_bound_to_skeleton")
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_active_material(surface) as ShaderMaterial
			if material != null and material.get_shader_parameter("use_makeup_texture") == true:
				makeup_materials.append(material)
			if material != null:
				if material.resource_name.begins_with("Irises-"):
					var iris: Color = material.get_shader_parameter("base_color")
					if iris.is_equal_approx(Color("6b4028")):
						brown_irises += 1
				for role: String in ["base", "normal", "specular", "gloss", "alpha", "makeup"]:
					if material.get_shader_parameter("use_" + role + "_texture") == true:
						var texture := material.get_shader_parameter(role + "_texture") as Texture2D
						var limit := 4096 if texture != null and (texture.resource_path.ends_with("/face_base.png") or texture.resource_path.ends_with("/face_makeup.png")) else 2048
						if texture == null or texture.get_width() > limit or texture.get_height() > limit:
							oversized += 1
						pbr_maps += 1
				if material.get_shader_parameter("use_normal_texture") == true:
					normal_materials.append(material)
					normal_levels.append(float(material.get_shader_parameter("normal_strength")))
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			vertices += positions.size()
			for v in range(positions.size()):
				var total := 0.0
				for j in range(4):
					var w := weights[v*4+j]
					total += w
					if not is_finite(w) or w < 0.0 or bones[v*4+j] < 0 or bones[v*4+j] >= mesh.skin.get_bind_count():
						invalid += 1
				if absf(total-1.0) > 0.001:
					invalid += 1
	_check(vertices > 15000 and invalid == 0, "all_exported_vertices_have_valid_normalized_skin")
	_check(brown_irises > 0, "custom_student_has_brown_irises")
	_check(originals.size() == 11 and originals.has("OriginalStockings") and originals.has("OriginalBra") and originals.has("OriginalUnderwear") and eye_layers.size() == 4, "source_clothing_underlayers_and_eye_meshes")
	var blouse := view.model.find_child("OriginalBlouse", true, false) as MeshInstance3D
	var no_front_overlay := blouse != null
	for surface in range(blouse.mesh.get_surface_count()):
		no_front_overlay = no_front_overlay and blouse.get_active_material(surface).resource_name != "StudentBlouseLining"
	_check(no_front_overlay, "runtime_blouse_has_no_added_front_lining_or_overlay")
	var stock_material := stockings.get_active_material(0) as ShaderMaterial
	var stock_color: Color = stock_material.get_shader_parameter("base_color")
	_check(stock_color.r < 0.05 and stock_material.get_shader_parameter("use_alpha_texture") == true, "combined_stockings_material_keeps_source_black_and_alpha")
	var eye_materials_ok := true
	for layer: MeshInstance3D in eye_layers:
		var material := layer.get_active_material(0) as ShaderMaterial
		var tint: Color = material.get_shader_parameter("base_color")
		eye_materials_ok = eye_materials_ok and tint.r < 0.05
		if str(layer.name) == "OriginalEyeReflection":
			eye_materials_ok = eye_materials_ok and float(material.get_shader_parameter("alpha_bias")) < -0.9
		else:
			eye_materials_ok = eye_materials_ok and material.get_shader_parameter("use_alpha_texture") == true
	_check(eye_materials_ok, "combined_eye_materials_use_shadow_masks_and_thin_reflection")
	_check(normal_materials.size() >= 10 and pbr_maps >= 35 and oversized == 0, "source_pbr_maps_bound_with_face_priority_budget")
	var source_config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/custom_student/source_preset.json"))
	_check(view.model.get_meta("source_preset", "") == source_config["preset_path"], "configured_full_preset_is_active_source")
	var receipts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/custom_student/vam_source/manifest.json"))
	var hashes_ok := true
	for file: Dictionary in receipts["files"]:
		var path: String = "res://assets/characters/custom_student/" + str(file["file"]).replace("\\", "/")
		hashes_ok = hashes_ok and FileAccess.get_sha256(path) == str(file["sha256"]).to_lower()
	_check(hashes_ok, "all_copied_var_assets_match_source_checksums")
	_check(makeup_materials.size() == 3 and makeup_materials[0].get_shader_parameter("makeup_texture") is Texture2D, "original_face_makeup_bound_to_uv_materials")
	var finite := true
	for clip: StringName in view.definition.authored_animations.get_animation_list():
		view.animator.play("authored/" + str(clip), 0.0)
		var animation := view.animator.get_animation("authored/" + str(clip))
		for sample in range(31):
			view.animator.seek(animation.length * sample / 30.0, true)
			view.animator.advance(0.0)
			skeleton.force_update_all_bone_transforms()
			for bone in range(skeleton.get_bone_count()):
				var pose := skeleton.get_bone_global_pose(bone)
				finite = finite and pose.is_finite() and pose.origin.length() < 3.0
	_check(finite, "all_thirty_one_clips_bounded_finite_poses")
	view.set_state("walk")
	if DisplayServer.get_name() != "headless":
		_setup_render(stage)
		for motion: String in ["idle", "walk", "run", "talk", "crouch_idle", "jump"]:
			view.set_state(motion)
			await create_timer(0.45).timeout
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://test-results/heroine_" + motion + ".png") == OK, "capture_" + motion)
			if motion == "idle":
				view.animator.pause()
				await RenderingServer.frame_post_draw
				var with_stockings := root.get_texture().get_image()
				stockings.visible = false
				await process_frame
				await RenderingServer.frame_post_draw
				_check(_difference(with_stockings, root.get_texture().get_image(), Rect2i(480, 400, 320, 280)) > 2.0, "stockings_change_actual_rendered_legs")
				stockings.visible = true
				view.animator.play()
		for action: StringName in [&"kneel_down", &"pickup", &"carry_books", &"rub_shoulder", &"reach_out"]:
			view.set_state("idle")
			_check(view.play_action(action), "play_" + str(action))
			await create_timer(1.3).timeout
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://test-results/heroine_" + str(action) + ".png") == OK, "capture_" + str(action))
		view.set_state("idle")
		await create_timer(0.4).timeout
		view.animator.pause()
		# Isolate material A/B pixels from secondary hair movement.
		for spring: Node in view.model.find_children("SpringHair", "SkeletonModifier3D", true, false):
			spring.set_simulation_enabled(false)
		var camera := stage.get_node("PreviewCamera") as Camera3D
		camera.position = Vector3(0, 1.62, -0.9)
		camera.look_at(Vector3(0, 1.61, 0))
		await RenderingServer.frame_post_draw
		var with_makeup := root.get_texture().get_image()
		_check(with_makeup.save_png("res://test-results/heroine_face_makeup.png") == OK, "capture_face_makeup")
		for layer: MeshInstance3D in eye_layers:
			layer.visible = false
		await process_frame
		await RenderingServer.frame_post_draw
		# Eye overlays are thin. Coarse eight-pixel samples can miss them entirely.
		var eye_difference := _difference(with_makeup, root.get_texture().get_image(), Rect2i(400, 180, 480, 400), 1)
		print("EYE_LAYER_PIXEL_DIFFERENCE=", eye_difference)
		_check(eye_difference > 1.0, "source_eye_layers_change_rendered_face")
		for layer: MeshInstance3D in eye_layers:
			layer.visible = true
		for material: ShaderMaterial in normal_materials:
			material.set_shader_parameter("normal_strength", 0.0)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(_difference(with_makeup, root.get_texture().get_image(), Rect2i(400, 180, 480, 400)) > 0.5, "normal_maps_change_actual_face_lighting")
		for index in range(normal_materials.size()):
			normal_materials[index].set_shader_parameter("normal_strength", normal_levels[index])
		for material: ShaderMaterial in makeup_materials:
			material.set_shader_parameter("makeup_strength", 0.0)
		await process_frame
		await RenderingServer.frame_post_draw
		var without := root.get_texture().get_image()
		var difference := 0.0
		for y in range(150, 600, 8):
			for x in range(400, 880, 8):
				var a := with_makeup.get_pixel(x, y)
				var b := without.get_pixel(x, y)
				difference += absf(a.r-b.r) + absf(a.g-b.g) + absf(a.b-b.b)
		_check(difference > 2.0, "makeup_changes_actual_rendered_face")
		for material: ShaderMaterial in makeup_materials:
			material.set_shader_parameter("makeup_strength", 1.0)
	stage.free()
	var preview := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(preview)
	await process_frame
	var actor := preview.get_node("Character") as CharacterPresentation
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_3
	preview._unhandled_input(key)
	_check(actor.state == "run", "independent_preview_run_control")
	key.physical_keycode = KEY_4
	preview._unhandled_input(key)
	_check(actor.state == "talk", "independent_preview_talk_control")
	key.physical_keycode = KEY_6
	preview._unhandled_input(key)
	_check(actor.current_action == &"pickup", "independent_preview_pickup_control")
	var before: float = preview.distance
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	preview._unhandled_input(wheel)
	_check(preview.distance < before, "independent_preview_zoom_control")
	preview.free()
	print("RIGGED_HEROINE_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)

func _setup_render(stage: Node3D) -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("c8d9df")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("fff4ec")
	world.environment.ambient_light_energy = 0.65
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, -140, 0)
	stage.add_child(light)
	var camera := Camera3D.new()
	camera.name = "PreviewCamera"
	stage.add_child(camera)
	camera.position = Vector3(0, 1.05, -3.5)
	camera.look_at(Vector3(0, 0.95, 0))
	camera.fov = 34.0
	camera.current = true

func _difference(a: Image, b: Image, area: Rect2i, stride: int = 8) -> float:
	var result := 0.0
	for y in range(area.position.y, area.end.y, stride):
		for x in range(area.position.x, area.end.x, stride):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			result += absf(p.r-q.r) + absf(p.g-q.g) + absf(p.b-q.b)
	return result
