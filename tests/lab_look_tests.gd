extends SceneTree
## Local test. Install the supplied look archives with tools/import_lab_looks.py first.
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _surface(lab: CharacterLab, label: String) -> ShaderMaterial:
	var mesh := lab.character.model.find_children("StudentBody*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	for index in range(mesh.get_surface_override_material_count()):
		var material := mesh.get_surface_override_material(index) as ShaderMaterial
		if material != null and material.resource_name == label:
			return material
	return null

func _select(lab: CharacterLab, kind: String, id: String) -> void:
	var picker := lab.look_pickers[kind]
	for index in range(picker.item_count):
		if picker.get_item_metadata(index) == id:
			picker.select(index)
			picker.item_selected.emit(index)
			return
	_check(false, "look_exists_" + id)

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/lab_look_" + label + ".png") == OK, "capture_" + label)

func _run() -> void:
	var lab := (load("res://scenes/characters/character_lab.tscn") as PackedScene).instantiate() as CharacterLab
	root.add_child(lab)
	lab.select_character(2)
	_check(lab.look_button.visible and lab.look_pickers["skin"].item_count == 4 and lab.look_pickers["eyes"].item_count == 15, "looks_available_on_nanako")
	if failures > 0:
		lab.free()
		quit(1)
		return
	lab.look_button.button_pressed = true
	lab.distance = 1.00
	lab.yaw = -0.11
	await process_frame
	var original_face := _surface(lab, "Face-1")
	var original_iris := _surface(lab, "Irises-1")
	var original_pupil := _surface(lab, "Pupils-1")
	var original_face_texture := original_face.get_shader_parameter("base_texture") as Texture2D
	await _capture("nanako_original")
	_select(lab, "skin", "riddler_brows")
	_select(lab, "eyes", "riddler_amber")
	var new_face := _surface(lab, "Face-1").get_shader_parameter("base_texture") as Texture2D
	var new_iris := _surface(lab, "Irises-1").get_shader_parameter("base_texture") as Texture2D
	var new_sclera := _surface(lab, "Sclera-1").get_shader_parameter("base_texture") as Texture2D
	_check(new_face != original_face_texture and new_face.get_width() == 4096 and new_face.resource_name.begins_with("riddler_skin"), "riddler_face_uses_source_4k_maps")
	_check(new_iris != null and new_sclera != null and new_iris.resource_name.begins_with("riddler_eyes") and new_sclera.resource_name.begins_with("riddler_eyes"), "riddler_applies_both_iris_and_sclera")
	_check(_surface(lab, "Pupils-1") == original_pupil and original_face.get_shader_parameter("base_texture") == original_face_texture, "pupil_and_shared_default_material_untouched")
	await _capture("nanako_riddler")
	_select(lab, "makeup", "soft_black")
	var decal := _surface(lab, "Face-1").get_shader_parameter("makeup_texture") as Texture2D
	_check(decal != null and decal.resource_name.begins_with("dasboot") and _surface(lab, "Face-1").get_shader_parameter("base_texture") == new_face, "dasboot_overlays_current_skin")
	_select(lab, "mouth", "vamjfd")
	var teeth := _surface(lab, "Teeth-1").get_shader_parameter("base_texture") as Texture2D
	_check(teeth != null and teeth.resource_name.begins_with("vamjfd"), "mouth_atlas_binds_to_mouth_surfaces")
	_select(lab, "skin", "")
	_select(lab, "eyes", "")
	_select(lab, "makeup", "")
	_select(lab, "mouth", "")
	_check(_surface(lab, "Face-1") == original_face and _surface(lab, "Irises-1") == original_iris, "original_restores_exact_material_objects")
	_select(lab, "eyes", "riddler_amber")
	lab.select_character(0)
	_check(not lab.look_button.visible, "original_vrm_uses_its_own_uvs")
	lab.select_character(3)
	_select(lab, "skin", "alter3go")
	_select(lab, "eyes", "riddler_teal")
	var alt_face := _surface(lab, "Face-1").get_shader_parameter("base_texture") as Texture2D
	var alt_limbs := _surface(lab, "Forearms-1").get_shader_parameter("base_texture") as Texture2D
	_check(alt_face.resource_name.begins_with("alter3go") and alt_limbs.resource_name.begins_with("alter3go"), "alter3go_face_and_limbs_use_matching_skin")
	await _capture("mengmeng_alter3go")
	lab.select_character(2)
	_check(lab.look_pickers["eyes"].get_selected_metadata() == "riddler_amber" and lab.look_pickers["skin"].get_selected_metadata() == "", "each_character_keeps_its_own_preview_selections")
	lab.free()
	print("LAB_LOOK_TESTS_COMPLETE failures=", failures)
	quit(0 if failures == 0 else 1)
