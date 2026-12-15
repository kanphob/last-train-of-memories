extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print("TEST_PASS " + label) if ok else printerr("TEST_FAIL " + label)
	if not ok:
		failures += 1

func _run() -> void:
	const BASE: String = "res://assets/characters/scene03_custom/"
	for file: String in ["female_rest.obj", "female_posed.obj"]:
		var mesh := load(BASE + "prepared/" + file) as ArrayMesh
		var triangles := 0
		var skinned := false
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
			skinned = skinned or (mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_BONES) != 0
		_check(triangles == 44474 and mesh.get_surface_count() == 29, file + "_geometry_and_materials_preserved")
		_check(not skinned and mesh.get_aabb().size.y > 1.7 and mesh.get_aabb().size.y < 1.9, file + "_static_natural_scale")
	var prepared := (load(BASE + "female_rig_base.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(prepared)
	_check(not prepared.get_meta("rig_ready", true) and prepared.find_children("*", "Skeleton3D", true, false).is_empty(), "prototype_does_not_claim_a_rig")
	var body := prepared.get_node("Body") as MeshInstance3D
	_check(absf(body.position.y + body.mesh.get_aabb().position.y) < 0.0001, "feet_origin_normalized")
	_check(FileAccess.file_exists(BASE + "exports/female_rig_base.glb"), "glb_handoff_export_exists")
	var handoff := (load(BASE + "exports/female_rig_base.glb") as PackedScene).instantiate() as Node3D
	_check(handoff.find_children("*", "MeshInstance3D", true, false).size() == 1 and handoff.find_children("*", "Skeleton3D", true, false).is_empty(), "glb_round_trip_is_valid_static_geometry")
	handoff.free()
	prepared.free()
	if DisplayServer.get_name() != "headless":
		var preview := load("res://scenes/characters/custom_female_rig_preview.tscn").instantiate() as Node3D
		root.add_child(preview)
		await create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/custom_female_head_preview.png") == OK, "rendered_head_preview")
		preview.free()
	print("CUSTOM_OBJ_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
