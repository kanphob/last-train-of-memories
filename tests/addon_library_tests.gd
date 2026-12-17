extends SceneTree
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _capture(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/addon_"+id+".png") == OK, "capture_"+id)

func _run() -> void:
	root.size = Vector2i(1280,720)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.menu.modes.current_tab = 1
	await process_frame
	await _capture("asset_menu")
	main._launch_assets()
	var gallery := main.asset_library as AddonAssetLibrary
	_check(gallery != null and not main.session.active and not main.menu.visible, "asset_library_opens_from_main_without_session")
	_check(gallery.packages.size() == 374 and gallery.scenes.size() >= 3, "source_catalog_and_converted_scenes_exist")
	var materials := 0
	for node: Node in gallery.scene_root.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if mesh.material_override is ShaderMaterial and mesh.material_override.resource_name.begins_with("ZRSX_"):
			materials += 1
	_check(materials > 30, "campus_uses_textures_on_existing_geometry")
	await create_timer(.5).timeout
	await _capture("textured_courtyard")
	for index in range(gallery.scenes.size()):
		gallery.select_scene(index+1)
		gallery.scene_picker.select(index+1)
		await create_timer(.6).timeout
		var record: Dictionary = gallery.scenes[index]
		var meshes := gallery.scene_root.find_children("*", "MeshInstance3D", true, false)
		var textured := 0
		for mesh: MeshInstance3D in meshes:
			for surface in range(mesh.mesh.get_surface_count()):
				var material := mesh.get_active_material(surface) as StandardMaterial3D
				if material != null and material.albedo_texture != null:
					textured += 1
		_check(meshes.size() > 10 and textured > 10 and gallery.camera.global_transform.is_finite(), str(record["id"])+"_loads_with_authored_materials_and_camera")
		await _capture(record["id"])
	gallery.search.text = "ZRSX.Texture_library"
	gallery.search.text_changed.emit(gallery.search.text)
	_check(gallery.listing.item_count == 1, "package_search_filters_catalog")
	gallery.listing.select(0)
	gallery.listing.item_selected.emit(0)
	gallery.image_listing.select(0)
	gallery.image_listing.item_selected.emit(0)
	_check(gallery.image_listing.item_count > 200 and gallery.preview.texture != null, "source_texture_preview_reads_archive")
	gallery.back_requested.emit()
	await process_frame
	_check(main.menu.visible and not is_instance_valid(main.asset_library), "back_restores_menu_and_disposes_scene")
	main.free()
	print("ADDON_LIBRARY_TESTS_COMPLETE failures=",failures)
	quit(0 if failures == 0 else 1)
