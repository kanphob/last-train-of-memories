extends SceneTree
## Requires the local meshes produced by tools/build_lab_wardrobe.py.
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _select(lab: CharacterLab, kind: String, id: String) -> bool:
	var picker := lab.look_pickers[kind]
	for index in range(picker.item_count):
		if picker.get_item_metadata(index) == id:
			picker.select(index)
			picker.item_selected.emit(index)
			return true
	return false

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/lab_wardrobe_" + label + ".png") == OK, "capture_" + label)

func _run() -> void:
	var lab := (load("res://scenes/characters/character_lab.tscn") as PackedScene).instantiate() as CharacterLab
	root.add_child(lab)
	lab.look_button.button_pressed = true
	for avatar in [2, 3]:
		lab.select_character(avatar)
		await process_frame
		var identity := str(lab.character.definition.identity_id)
		var wardrobe := lab.wardrobe
		_check(lab.look_pickers["hair"].item_count == 14 and lab.look_pickers["lashes"].item_count == 4, identity + "_all_wardrobe_options_present")
		var original_hair := lab.character.model.find_child("NewGuideHair", true, false) as Node3D
		var all_hair := true
		for record: Dictionary in wardrobe.options("hair"):
			all_hair = _select(lab, "hair", record["id"]) and wardrobe._active_ids.get("hair") == record["id"] and is_instance_valid(wardrobe._hair_anchor) and not original_hair.visible and all_hair
			await process_frame
		_check(all_hair, identity + "_all_13_haircuts_mount_and_hide_the_original")
		_select(lab, "hair", "bun_high" if avatar == 2 else "long10")
		_select(lab, "hair_color", "brown" if avatar == 2 else "rose")
		var all_lashes := true
		for record: Dictionary in wardrobe.options("lashes"):
			all_lashes = _select(lab, "lashes", record["id"]) and wardrobe._active_ids.get("lashes") == record["id"] and is_instance_valid(wardrobe._installed.get("lashes")) and all_lashes
			await process_frame
		_check(all_lashes, identity + "_all_3_lash_sets_mount_separately_from_hair")
		lab.distance = .78
		lab.yaw = .05
		await process_frame
		await _capture(identity + "_lashes")
		var correct_skin := true
		for part: String in ["blouse", "skirt", "socks"]:
			correct_skin = _select(lab, part, part + "_source") and correct_skin
			var layer: Node3D = wardrobe._installed.get(part)
			var original := lab.character.model.find_child(LabWardrobePreview.ORIGINALS[part][0], true, false) as Node3D
			correct_skin = layer != null and not original.visible and correct_skin
			if layer != null:
				for node: MeshInstance3D in layer.get_children():
					correct_skin = node.skin != null and node.get_node_or_null(node.skeleton) == wardrobe._skeleton and correct_skin
		_check(correct_skin, identity + "_three_garments_bind_to_original_animation_rig")
		lab.distance = 3.3
		lab.yaw = .12
		await process_frame
		await _capture(identity + "_outfit")
		wardrobe._last_head.origin += Vector3(.1, 0, 0)
		wardrobe.tick(1.0 / 60.0)
		_check(wardrobe._sway.length() > .001, identity + "_hair_has_motion_response")
		lab.hair_button.button_pressed = false
		_check(wardrobe._sway.is_zero_approx(), identity + "_hair_toggle_resets_motion")
		lab.hair_button.button_pressed = true
		for part: String in ["hair", "lashes", "blouse", "skirt", "socks"]:
			_select(lab, part, "")
		_check(original_hair.visible and wardrobe._active_ids.values().all(func(id: String) -> bool: return id.is_empty()), identity + "_original_wardrobe_restores")
	lab.free()
	print("LAB_WARDROBE_TESTS_COMPLETE failures=", failures)
	quit(0 if failures == 0 else 1)
