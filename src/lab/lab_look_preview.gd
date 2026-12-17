class_name LabLookPreview
extends RefCounted
## Local texture previews on the named students' existing VaM UVs and shader.
const ROOT := "res://assets/characters/lab_looks/local/"
const KINDS: Array[String] = ["skin", "eyes", "makeup", "mouth"]
const LABELS: Dictionary[String, String] = {"skin": "ผิว", "eyes": "ดวงตา", "makeup": "แต่งตา", "mouth": "ช่องปาก"}
const SLOTS: Array[String] = ["base", "normal", "specular", "gloss", "makeup"]
const SURFACE := preload("res://assets/characters/custom_student/shaders/source_surface.gdshader")

var _catalog: Dictionary = {}
var _surfaces: Array[Dictionary] = []
var _textures: Dictionary[String, ImageTexture] = {}
var _active_materials: Array[ShaderMaterial] = []
var _retired_materials: Array[ShaderMaterial] = []

func load_catalog() -> void:
	if FileAccess.file_exists(ROOT + "catalog.json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "catalog.json"))
		if data is Dictionary:
			_catalog = data

func attach(model: Node3D) -> void:
	_retire_materials()
	_surfaces.clear()
	_textures.clear()
	if not model.get_meta("independent_rig", false):
		return
	for node: Node in model.find_children("StudentBody*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for index in range(mesh.get_surface_override_material_count()):
			var material := mesh.get_surface_override_material(index) as ShaderMaterial
			if material == null or material.shader != SURFACE:
				continue
			var region := _region(material.resource_name.get_slice("-", 0))
			if not region.is_empty():
				_surfaces.append({"mesh": mesh, "index": index, "original": material, "region": region})

func can_preview() -> bool:
	return not _surfaces.is_empty() and KINDS.any(func(kind: String) -> bool: return not options(kind).is_empty())

func options(kind: String) -> Array:
	return _catalog.get(kind, [])

func apply(selection: Dictionary) -> void:
	_retire_materials()
	var groups: Dictionary = {}
	var makeup_id: String = selection.get("makeup", "")
	for kind: String in KINDS:
		if kind == "makeup":
			continue
		groups.merge(_record(kind, selection.get(kind, "")).get("groups", {}))
	var makeup: Dictionary = _record("makeup", makeup_id).get("groups", {}).get("face", {})
	var next_textures: Dictionary[String, ImageTexture] = {}
	var materials: Dictionary[ShaderMaterial, ShaderMaterial] = {}
	for surface: Dictionary in _surfaces:
		var region: String = surface["region"]
		var mesh: MeshInstance3D = surface["mesh"]
		var original: ShaderMaterial = surface["original"]
		var replace: bool = groups.has(region)
		var override_makeup := region == "face" and (makeup_id == "none" or not makeup.is_empty())
		if not replace and not override_makeup:
			mesh.set_surface_override_material(surface["index"], original)
			continue
		if not materials.has(original):
			var material := original.duplicate() as ShaderMaterial
			var maps: Dictionary = groups.get(region, {}).duplicate()
			if override_makeup:
				maps.erase("makeup")
				maps.merge(makeup)
			if replace:
				material.set_shader_parameter("base_color", Color.WHITE)
			if _set_maps(material, region, maps, replace, override_makeup, next_textures):
				materials[original] = material
				_active_materials.append(material)
			else:
				materials[original] = original
		mesh.set_surface_override_material(surface["index"], materials[original])
	_textures = next_textures

func _retire_materials() -> void:
	# The renderer may still consume a surface assignment from this frame.
	if not _active_materials.is_empty() and DisplayServer.get_name() != "headless":
		_retired_materials.append_array(_active_materials)
		if not RenderingServer.frame_post_draw.is_connected(_release_retired_materials):
			RenderingServer.frame_post_draw.connect(_release_retired_materials, CONNECT_ONE_SHOT)
	_active_materials.clear()

func _release_retired_materials() -> void:
	_retired_materials.clear()

func _record(kind: String, look_id: String) -> Dictionary:
	for option: Dictionary in options(kind):
		if option["id"] == look_id:
			return option
	return {}

func _set_maps(material: ShaderMaterial, region: String, maps: Dictionary, replace: bool, makeup: bool, kept: Dictionary[String, ImageTexture]) -> bool:
	for slot: String in SLOTS:
		if not replace and not (makeup and slot == "makeup"):
			continue
		var path: String = maps.get(slot, "")
		if path.is_empty():
			material.set_shader_parameter("use_%s_texture" % slot, false)
			continue
		var maximum := 4096 if ((region == "face" or region == "iris") and slot in ["base", "makeup"]) else 2048
		var key := "%s:%s:%s" % [path, slot, maximum]
		var texture: ImageTexture = kept.get(key, _textures.get(key))
		if texture == null:
			var image := Image.load_from_file(ROOT + path)
			if image == null or image.is_empty():
				push_warning("Character Lab could not read texture " + path)
				return false
			var largest := maxi(image.get_width(), image.get_height())
			if largest > maximum:
				var scale := float(maximum) / largest
				image.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_BILINEAR)
			image.generate_mipmaps(slot == "normal")
			texture = ImageTexture.create_from_image(image)
			texture.resource_name = path.get_file()
		kept[key] = texture
		material.set_shader_parameter("%s_texture" % slot, texture)
		material.set_shader_parameter("use_%s_texture" % slot, true)
	return true

func _region(label: String) -> String:
	match label:
		"Face", "Lips", "Nostrils": return "face"
		"Head", "Neck", "Ears", "Torso", "Hips": return "torso"
		"Legs", "Hands", "Feet", "Forearms", "Shoulders", "Fingernails", "Toenails": return "limbs"
		"Irises": return "iris"
		"Sclera": return "sclera"
		"Gums", "Teeth", "InnerMouth", "Tongue": return "mouth"
	return ""
