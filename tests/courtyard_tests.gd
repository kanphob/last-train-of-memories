extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _run() -> void:
	var world := preload("res://scenes/world/school_courtyard.tscn").instantiate() as Node3D
	root.add_child(world)
	var environment := (world.get_node("Lighting/MorningEnvironment") as WorldEnvironment).environment
	var sun := world.get_node("Lighting/MorningSun") as DirectionalLight3D
	var sky_material := environment.sky.sky_material as ShaderMaterial
	_check(environment.background_mode == Environment.BG_SKY and sky_material != null and sky_material.shader.resource_path.ends_with("morning_sky.gdshader"), "blue_morning_cloud_sky")
	_check(sky_material.get_shader_parameter("cloud_speed") > 0.0 and environment.sky.process_mode == Sky.PROCESS_MODE_REALTIME, "drifting_clouds_realtime_sky")
	_check(sun.shadow_enabled and sun.directional_shadow_max_distance <= 65.0 and sun.light_angular_distance > 0.0, "bounded_soft_sun_shadows")
	_check(environment.ambient_light_energy >= 0.6 and environment.glow_intensity <= 0.1 and environment.glow_bloom < 0.03, "readable_ambient_subtle_bloom")
	_check(not environment.sdfgi_enabled and not environment.ssil_enabled and not environment.volumetric_fog_enabled, "no_expensive_gi_or_volumetrics")
	_check(world.get_node("Architecture/SchoolBuilding").scene_file_path.ends_with("school_building.tscn"), "replaceable_school_module")
	_check(world.get_node("Architecture/EntranceGate").scene_file_path.ends_with("entrance_gate.tscn"), "entrance_module")
	var trees: int = 0
	for node: Node in world.get_node("Landscape").get_children():
		if node.scene_file_path.ends_with("cherry_tree.tscn"):
			trees += 1
	_check(trees == 6, "six_blossom_trees")
	var foliage := world.get_node("Landscape/CherryTree/Foliage") as MeshInstance3D
	var breeze := foliage.material_override as ShaderMaterial
	_check(breeze != null and breeze.get_shader_parameter("breeze_strength") > 0.0 and foliage.extra_cull_margin >= 0.1, "gentle_breeze_with_culling_margin")
	_check(world.get_node("Props").get_child_count() == 4, "four_benches")
	var board := world.get_node("WelcomeNotice") as TownInteractable
	_check(board.entity_id == "town_notice" and board.position.is_equal_approx(Vector3(2, 1, -2)), "bulletin_interaction_preserved")
	_check((world.get_node("Classmate") as TownInteractable).entity_id == "npc:main_f_01", "npc_preserved")
	_check(world.find_children("*", "Camera3D", true, false).is_empty(), "world_has_no_competing_camera")
	await physics_frame
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	for at: Vector3 in [Vector3(-1.6, 0, 2), Vector3(0, 0, 4), Vector3(2, 0, 0)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2, at - Vector3.UP, 1))
		_check(not hit.is_empty() and absf(hit.position.y) < 0.01, "clear_spawn_and_interaction_floor_" + str(at))
	var tree_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(10, 1, 2), Vector3(12, 1, 2), 1))
	_check(not tree_hit.is_empty() and tree_hit.collider.name == "TrunkCollision", "tree_collision")
	var school_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(8, 1, -8), Vector3(8, 1, -17), 1))
	_check(not school_hit.is_empty(), "school_exterior_collision")
	if DisplayServer.get_name() != "headless":
		var paving := world.get_node("Grounds/WarmPaving") as MultiMeshInstance3D
		_check(absf(paving.multimesh.get_instance_transform(0).basis.determinant()) > 0.9, "paving_buffer_saved")
		var glass := world.get_node("Architecture/SchoolBuilding/FacadeBay/WindowGlass") as MultiMeshInstance3D
		_check(absf(glass.multimesh.get_instance_transform(0).basis.determinant()) > 0.9, "window_buffer_saved")
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.current = true
		camera.fov = 55
		camera.position = Vector3(24, 20, 28)
		camera.look_at(Vector3(0, 1.7, -1))
		await create_timer(3.0).timeout
		await RenderingServer.frame_post_draw
		print("COURTYARD_RENDER_STATS fps=%d draw_calls=%d" % [Engine.get_frames_per_second(), root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		_check(root.get_texture().get_image().save_png("res://test-results/courtyard_overview.png") == OK, "capture_overview")
		camera.position = Vector3(0, 2.4, 24)
		camera.look_at(Vector3(0, 3.5, -8))
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/courtyard_entrance.png") == OK, "capture_entrance")
		camera.position = Vector3(0, 2.4, 8)
		camera.look_at(Vector3(0, 18, 2))
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		var first_sky := root.get_texture().get_image()
		await create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		var next_sky := root.get_texture().get_image()
		var changed: int = 0
		for x in range(0, next_sky.get_width(), 48):
			for y in range(0, next_sky.get_height(), 48):
				var difference: Color = next_sky.get_pixel(x, y) - first_sky.get_pixel(x, y)
				if absf(difference.r) + absf(difference.g) + absf(difference.b) > 0.003:
					changed += 1
		_check(changed > 2, "sky_changes_over_time")
		_check(next_sky.save_png("res://test-results/morning_sky.png") == OK, "capture_morning_sky")
	world.free()
	print("COURTYARD_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
