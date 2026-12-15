extends SceneTree
## Render real profiles; optionally select output prefix after --.
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var prefix: String = args[0] if not args.is_empty() else "student_head_after"
	var scene := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(scene)
	scene.set_process(false)
	scene.get_node("CanvasLayer").hide()
	var actor: CharacterPresentation = scene.character
	actor.set_state("idle")
	actor.animator.pause()
	var springs := actor.model.find_children("SpringHair", "SkeletonModifier3D", true, false)
	if not springs.is_empty(): springs[0].set_simulation_enabled(false)
	var skeleton := actor.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var head_bone := skeleton.find_bone(actor.model.get_meta("humanoid_bones")["head"])
	skeleton.force_update_all_bone_transforms()
	var focus := skeleton.global_transform * skeleton.get_bone_global_pose(head_bone).origin + Vector3(0, 0.06, 0)
	var camera: Camera3D = scene.camera
	camera.fov = 28.0
	var hair := actor.model.find_child("NewGuideHair", true, false) as MeshInstance3D
	var loose := actor.model.find_child("NewLooseHair", true, false) as MeshInstance3D
	var body := actor.model.find_child("StudentBody", true, false) as MeshInstance3D
	_check(hair != null and hair.skin != null, "head_hair_remains_skinned")
	if actor.model.get_meta("head_fit_revision", 1) >= 4:
		_check(loose != null and loose.skin != null and loose.get_node_or_null(loose.skeleton) == skeleton, "loose_clumps_bound_to_same_head_rig")
	if DisplayServer.get_name() != "headless":
		for shot: String in ["front", "left", "right", "rear"]:
			var offset := Vector3(0, 0, -0.66)
			if shot == "left": offset = Vector3(-0.66, 0, -0.015)
			if shot == "right": offset = Vector3(0.66, 0, -0.015)
			if shot == "rear": offset = Vector3(0, 0, 0.66)
			camera.position = focus + offset
			camera.look_at(focus)
			await process_frame
			await RenderingServer.frame_post_draw
			var with_hair := root.get_texture().get_image()
			_check(with_hair.save_png("res://test-results/" + prefix + "_" + shot + ".png") == OK, "capture_" + shot)
			if loose != null and shot == "rear":
				loose.hide()
				await process_frame
				await RenderingServer.frame_post_draw
				var without_loose := root.get_texture().get_image()
				var change := _detail_difference(with_hair, without_loose)
				print("LOOSE_HAIR_RENDER_CHANGE=", change)
				_check(change > 5.0, "new_clumps_change_actual_rear_render")
				_check(without_loose.save_png("res://test-results/" + prefix + "_rear_base.png") == OK, "capture_rear_without_loose_clumps")
				loose.show()
			if shot in ["left", "right"]:
				hair.hide()
				if loose != null: loose.hide()
				await process_frame
				await RenderingServer.frame_post_draw
				var skin_only := root.get_texture().get_image()
				_check(skin_only.save_png("res://test-results/" + prefix + "_" + shot + "_skin.png") == OK, "capture_" + shot + "_without_hair")
				if not prefix.ends_with("before"):
					var ratio := _ear_visibility(body, camera, with_hair, skin_only)
					print("EAR_SKIN_VISIBLE_", shot, "=", ratio)
					_check(ratio >= 0.75, shot + "_ear_stays_skin_colored_with_hair")
					if actor.model.get_meta("head_fit_revision", 1) >= 3:
						_check(_side_hair_coverage(body, camera, with_hair, skin_only, false) >= 0.65, shot + "_temple_hair_mass_present")
						_check(_side_hair_coverage(body, camera, with_hair, skin_only, true) >= 0.65, shot + "_rear_ear_hair_mass_present")
				hair.show()
				if loose != null: loose.show()
	scene.free()
	print("STUDENT_HEAD_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)

func _ear_visibility(body: MeshInstance3D, camera: Camera3D, with_hair: Image, skin_only: Image) -> float:
	var samples: int = 0
	var visible: int = 0
	for surface in range(body.mesh.get_surface_count()):
		if not body.get_active_material(surface).resource_name.begins_with("Ears-"):
			continue
		var arrays := body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for local: Vector3 in vertices:
			var point := body.global_transform * local
			if point.x * camera.position.x <= 0.0 or absf(point.x) < 0.080 or point.y < 1.635 or point.y > 1.668:
				continue
			var projected := camera.unproject_position(point)
			var pixel := Vector2i(projected)
			if pixel.x < 0 or pixel.x >= with_hair.get_width() or pixel.y < 0 or pixel.y >= with_hair.get_height():
				continue
			var actual := with_hair.get_pixelv(pixel)
			var expected := skin_only.get_pixelv(pixel)
			if expected.r < 0.45:
				continue
			samples += 1
			if (absf(actual.r-expected.r) + absf(actual.g-expected.g) + absf(actual.b-expected.b)) / 3.0 < 0.12:
				visible += 1
	print("EAR_SAMPLE_COUNT=", samples)
	return float(visible) / samples if samples > 20 else 0.0

func _side_hair_coverage(body: MeshInstance3D, camera: Camera3D, with_hair: Image, skin_only: Image, rear: bool) -> float:
	var samples: int = 0
	var covered: int = 0
	for surface in range(body.mesh.get_surface_count()):
		var name := body.get_active_material(surface).resource_name
		if not name.begins_with("Head-" if rear else "Face-"):
			continue
		var arrays := body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var positions: Array[Vector3] = []
		positions.assign(vertices)
		# Head skin is much coarser than the ear. Include triangle interiors so
		# a narrow rear-ear patch is not judged from a single source vertex.
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i+1]]
			var c := vertices[indices[i+2]]
			for weights: Vector3 in [Vector3(0.3333, 0.3333, 0.3334), Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]:
				positions.append(a*weights.x + b*weights.y + c*weights.z)
		for local: Vector3 in positions:
			var point := body.global_transform * local
			if point.x * camera.position.x <= 0.0 or absf(point.x) < (0.045 if rear else 0.060):
				continue
			if rear:
				if point.y < 1.635 or point.y > 1.655 or point.z < 0.055 or point.z > 0.068:
					continue
			elif point.y < 1.655 or point.y > 1.680 or point.z < -0.037 or point.z > -0.014:
				continue
			var pixel := Vector2i(camera.unproject_position(point))
			if pixel.x < 0 or pixel.x >= with_hair.get_width() or pixel.y < 0 or pixel.y >= with_hair.get_height():
				continue
			var actual := with_hair.get_pixelv(pixel)
			var expected := skin_only.get_pixelv(pixel)
			if expected.r < 0.45:
				continue
			samples += 1
			if (expected.r + expected.g + expected.b - actual.r - actual.g - actual.b) / 3.0 > 0.25:
				covered += 1
	var ratio := float(covered) / samples if samples >= 5 else 0.0
	print("SIDE_HAIR_", "REAR" if rear else "TEMPLE", " samples=", samples, " covered=", ratio)
	return ratio

func _detail_difference(a: Image, b: Image) -> float:
	var change := 0.0
	for y in range(40, 660, 4):
		for x in range(250, 1030, 4):
			var first := a.get_pixel(x, y)
			var second := b.get_pixel(x, y)
			change += absf(first.r-second.r) + absf(first.g-second.g) + absf(first.b-second.b)
	return change
