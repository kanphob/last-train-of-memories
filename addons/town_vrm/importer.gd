@tool
extends EditorImportPlugin
## Deliberately limited VRM 1 importer: native glTF skin/texture data and humanoid map.
## Original bytes and license metadata are preserved. Not a full MToon/VRM runtime.
const MotionBuilder = preload("res://addons/town_vrm/motion_builder.gd")

func _get_importer_name() -> String:
	return "town.vrm1"

func _get_visible_name() -> String:
	return "Town VRM 1 Humanoid"

func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(["vrm"])

func _get_save_extension() -> String:
	return "scn"

func _get_resource_type() -> String:
	return "PackedScene"

func _get_format_version() -> int:
	return 3

func _get_preset_count() -> int:
	return 1

func _get_preset_name(_index: int) -> String:
	return "Gameplay"

func _get_import_options(_path: String, _preset_index: int) -> Array[Dictionary]:
	return [{"name": "animation/add_test_motion", "default_value": true}]

func _import(source_file: String, save_path: String, options: Dictionary, _platform_variants: Array[String], _gen_files: Array[String]) -> Error:
	var bytes := FileAccess.get_file_as_bytes(source_file)
	if bytes.size() < 20 or bytes.decode_u32(0) != 0x46546c67 or bytes.decode_u32(4) != 2:
		return ERR_FILE_UNRECOGNIZED
	var json_size := bytes.decode_u32(12)
	if bytes.decode_u32(16) != 0x4e4f534a or json_size > bytes.size() - 20:
		return ERR_FILE_CORRUPT
	var parsed: Variant = JSON.parse_string(bytes.slice(20, 20 + json_size).get_string_from_utf8())
	if not parsed is Dictionary:
		return ERR_PARSE_ERROR
	var json: Dictionary = parsed
	var vrm: Dictionary = json.get("extensions", {}).get("VRMC_vrm", {})
	if vrm.get("specVersion", "") != "1.0":
		push_error("Town importer supports VRM 1.0 only: " + source_file)
		return ERR_UNAVAILABLE
	# VRM-specific rendering is replaced below; native glTF retains skins, morphs,
	# textures, alpha modes and culling. Unsupported optional extensions are ignored.
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	# Keep each avatar's embedded textures private to its imported scene. Native
	# extraction with unnamed buffers would otherwise create colliding PNG names.
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	state.filename = source_file.get_file()
	var error := document.append_from_buffer(bytes, source_file.get_base_dir(), state)
	if error != OK:
		return error
	var scene := document.generate_scene(state) as Node3D
	if scene == null:
		return ERR_CANT_CREATE
	scene.set_meta("vrm_source", source_file)
	scene.set_meta("vrm_meta", vrm.get("meta", {}))
	scene.set_meta("vrm_version", "1.0")
	var skeleton := _find_skeleton(scene)
	if skeleton == null:
		scene.free()
		return ERR_INVALID_DATA
	var bone_names: Dictionary[String, String] = {}
	var human_bones: Dictionary = vrm.get("humanoid", {}).get("humanBones", {})
	var nodes: Array = json.get("nodes", [])
	for human_name: String in human_bones:
		var index: int = human_bones[human_name].get("node", -1)
		if index >= 0 and index < nodes.size():
			var bone_name: String = nodes[index].get("name", "")
			if skeleton.find_bone(bone_name) >= 0:
				bone_names[human_name] = bone_name
	scene.set_meta("humanoid_bones", bone_names)
	_convert_meshes(scene, scene)
	_convert_materials(scene)
	if options.get("animation/add_test_motion", true):
		MotionBuilder.add_library(scene, skeleton, bone_names)
	var packed := PackedScene.new()
	error = packed.pack(scene)
	if error == OK:
		# Lossless compression preserves the embedded textures and skeletons.
		error = ResourceSaver.save(packed, save_path + ".scn", ResourceSaver.FLAG_COMPRESS)
	scene.free()
	return error

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _convert_meshes(node: Node, scene: Node3D) -> void:
	# GLTFDocument generates editor ImporterMesh nodes. Convert before saving,
	# so the packed game scene contains runtime ArrayMesh resources and skins.
	if node is ImporterMeshInstance3D:
		var source := node as ImporterMeshInstance3D
		var mesh_node := MeshInstance3D.new()
		mesh_node.name = source.name
		mesh_node.transform = source.transform
		mesh_node.mesh = source.mesh.get_mesh()
		mesh_node.skin = source.skin
		mesh_node.skeleton = source.skeleton_path
		mesh_node.layers = source.layer_mask
		source.replace_by(mesh_node)
		mesh_node.owner = scene
		source.free()
		node = mesh_node
	for child: Node in node.get_children():
		_convert_meshes(child, scene)

func _convert_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		for index in range(mesh_node.mesh.get_surface_count()):
			var source := mesh_node.get_active_material(index) as StandardMaterial3D
			if source == null:
				continue
			# Blended eyes/lashes retain native transparency; opaque/cutout surfaces
			# use textured soft toon shading, including their imported alpha cutoffs.
			if source.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
				continue
			var material := ShaderMaterial.new()
			material.shader = preload("res://assets/shaders/soft_toon.gdshader")
			material.resource_name = source.resource_name
			material.set_shader_parameter("base_color", source.albedo_color)
			material.set_shader_parameter("use_base_texture", source.albedo_texture != null)
			material.set_shader_parameter("base_texture", source.albedo_texture)
			material.set_shader_parameter("alpha_cutoff", source.alpha_scissor_threshold if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
			material.set_shader_parameter("double_sided", source.cull_mode == BaseMaterial3D.CULL_DISABLED)
			var label := source.resource_name.to_lower()
			var preset: ShaderMaterial = preload("res://assets/materials/clothing.tres")
			if label.contains("skin"):
				preset = preload("res://assets/materials/skin.tres")
			elif label.contains("hair"):
				preset = preload("res://assets/materials/hair.tres")
			for parameter: String in ["shadow_tint", "shade_softness", "roughness", "highlight_strength"]:
				material.set_shader_parameter(parameter, preset.get_shader_parameter(parameter))
			mesh_node.set_surface_override_material(index, material)
	for child: Node in node.get_children():
		_convert_materials(child)
