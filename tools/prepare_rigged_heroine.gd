extends SceneTree
## Wrap native GLB with local humanoid metadata, soft materials and fallback clips.
const BASE: String = "res://assets/characters/custom_student/"
const MotionBuilder = preload("res://addons/town_vrm/motion_builder.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var model := load(BASE + "heroine_skinned.glb").instantiate() as Node3D
	root.add_child(model)
	var mapping: Dictionary[String, String] = {}
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE + "build_report.json"))
	mapping.assign(report["humanoid_bones"])
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for key: String in mapping:
		assert(skeleton.find_bone(mapping[key]) >= 0, "Missing humanoid bone " + key)
	model.set_meta("humanoid_bones", mapping)
	model.set_meta("identity_id", "custom_student_01")
	model.set_meta("rig_ready", true)
	model.set_meta("body_source", "femalecustom.obj")
	model.set_meta("independent_rig", true)
	model.set_meta("wardrobe_source", "original VaM preset")
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE + "material_profile.json"))
	var builder = preload("res://tools/student_material_builder.gd")
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for index in range(mesh_node.mesh.get_surface_count()):
			var source := mesh_node.get_active_material(index) as StandardMaterial3D
			if source != null:
				mesh_node.set_surface_override_material(index, builder.build(source, str(node.name), profile))
	model.set_meta("source_preset", profile["preset"])
	model.set_meta("var_materials", true)
	model.set_meta("shape_profile", report.get("shape_profile", {}))
	model.set_meta("head_fit_revision", report.get("head_fit_revision", 1))
	model.set_meta("loose_hair", report.get("loose_hair", {}))
	model.set_meta("hair_physics", report.get("hair_physics", {}))
	if report.has("hair_physics"):
		var spring := StudentSpringHair.new()
		spring.name = "SpringHair"
		spring.chain_definitions.assign(report["hair_physics"]["chains"])
		skeleton.add_child(spring)
		spring.owner = model
	MotionBuilder.add_library(model, skeleton, mapping)
	var packed := PackedScene.new()
	assert(packed.pack(model) == OK)
	assert(ResourceSaver.save(packed, BASE + "heroine_runtime.tscn") == OK)
	print("HEROINE_PREPARED bones=%d skeleton_path=%s" % [skeleton.get_bone_count(), model.get_path_to(skeleton)])
	model.free()
	quit()
