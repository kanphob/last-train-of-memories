extends SceneTree
## Offline native wrapper: explicit source look, stable IDs, shared uniform maps.
const MotionBuilder = preload("res://addons/town_vrm/motion_builder.gd")
const Materials = preload("res://tools/student_material_builder.gd")
const STUDENTS: Array[Dictionary] = [
	{"base": "res://assets/characters/custom_student/", "name": "nanako", "id": "custom_student_01"},
	{"base": "res://assets/characters/imported_student_02/", "name": "mengmeng", "id": "custom_student_02"},
]

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	for info: Dictionary in STUDENTS: _prepare(info)
	quit()

func _prepare(info: Dictionary) -> void:
	var base: String = info["base"]
	var model := load(base+info["name"]+".glb").instantiate() as Node3D
	root.add_child(model)
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"build_report.json"))
	var mapping: Dictionary[String, String] = {}
	mapping.assign(report["humanoid_bones"])
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for key: String in mapping: assert(skeleton.find_bone(mapping[key]) >= 0, "Missing bone "+key)
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"material_profile.json"))
	# Reuse identical wardrobe images without sharing mutable surface materials.
	if info["name"] == "mengmeng":
		for record: Dictionary in profile["materials"].values():
			for role: String in record["maps"]:
				var relative: String = record["maps"][role]
				var shared: String = Materials.BASE+relative
				if FileAccess.file_exists(shared) and FileAccess.get_sha256(base+relative) == FileAccess.get_sha256(shared):
					record["maps"][role] = shared
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for index in range(mesh_node.mesh.get_surface_count()):
			var source := mesh_node.get_active_material(index) as StandardMaterial3D
			assert(source != null, "Material slot missing on "+str(node.name))
			mesh_node.set_surface_override_material(index, Materials.build(source, str(node.name), profile, base))
	for pair: Array in [
		["humanoid_bones", mapping], ["identity_id", info["id"]],
		["character_name", info["name"]], ["rig_ready", true], ["independent_rig", true],
		["var_materials", true], ["source_preset", profile["preset"]],
		["source_body_sha256", report["source_body_sha256"]],
		["head_fit_revision", report["head_fit_revision"]], ["shape_profile", report["shape_profile"]],
		["hair_physics", report["hair_physics"]], ["loose_hair", report["loose_hair"]],
	]: model.set_meta(pair[0], pair[1])
	var spring := StudentSpringHair.new()
	spring.name = "SpringHair"
	spring.chain_definitions.assign(report["hair_physics"]["chains"])
	skeleton.add_child(spring)
	spring.owner = model
	MotionBuilder.add_library(model, skeleton, mapping)
	var packed := PackedScene.new()
	assert(packed.pack(model) == OK)
	assert(ResourceSaver.save(packed, base+info["name"]+".scn", ResourceSaver.FLAG_COMPRESS) == OK)
	print("NAMED_STUDENT_PREPARED ", info["name"], " bones=", skeleton.get_bone_count(), " preset=", profile["preset"])
	model.free()
