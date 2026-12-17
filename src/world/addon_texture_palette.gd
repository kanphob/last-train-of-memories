class_name AddonTexturePalette
extends RefCounted
const ROOT := "res://assets/world/addon_library/local/"
const SHADER := preload("res://assets/world/addon_library/pastel_surface.gdshader")
static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _textures: Dictionary[String, ImageTexture] = {}

static func apply(world: Node3D) -> int:
	if not FileAccess.file_exists(ROOT + "textures.json"):
		return 0
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "textures.json"))["active"]
	var changed := 0
	for node: Node in world.find_children("*", "GeometryInstance3D", true, false):
		var role := _role(node)
		if not maps.has(role):
			continue
		var geometry := node as GeometryInstance3D
		var original: StandardMaterial3D
		if geometry is MeshInstance3D:
			original = geometry.get_active_material(0) as StandardMaterial3D
		elif geometry is MultiMeshInstance3D:
			original = geometry.material_override as StandardMaterial3D
			if original == null:
				original = geometry.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		var tint := original.albedo_color if original != null else Color.WHITE
		var key := role + tint.to_html()
		if not _textures.has(role):
			var image := Image.load_from_file(ROOT + str(maps[role]))
			if image == null or image.is_empty():
				continue
			if maxi(image.get_width(), image.get_height()) > 1024:
				var scale := 1024.0 / maxi(image.get_width(), image.get_height())
				image.resize(roundi(image.get_width()*scale), roundi(image.get_height()*scale), Image.INTERPOLATE_BILINEAR)
			image.generate_mipmaps()
			_textures[role] = ImageTexture.create_from_image(image)
		if not _materials.has(key):
			var material := ShaderMaterial.new()
			material.resource_name = "ZRSX_" + role
			material.shader = SHADER
			material.set_shader_parameter("base_color", tint)
			material.set_shader_parameter("surface_texture", _textures[role])
			material.set_shader_parameter("world_scale", 0.5 if role in ["plaster", "brick", "wood"] else 1.0)
			material.set_shader_parameter("texture_strength", 0.2 if role in ["plaster", "soil"] else 0.4)
			_materials[key] = material
		node.material_override = _materials[key]
		changed += 1
	return changed

static func _role(node: Node) -> String:
	var label := String(node.name)
	if label.begins_with("WarmPaving"): return "paving"
	if label.begins_with("PalePaving"): return "tiles"
	if label == "Ground": return "soil"
	if label.begins_with("SeatSlat") or label.begins_with("BackSlat"): return "wood"
	if label.begins_with("Trunk") or label.begins_with("Branch"): return "bark"
	if label.begins_with("SideWall") or label.begins_with("BackWall"): return "brick"
	if label == "Base" and String(node.get_parent().name).begins_with("Planter"): return "stone"
	if label.begins_with("Wall") or label.begins_with("Lintel"): return "plaster"
	if label.begins_with("Column") or label.begins_with("Step") or label.begins_with("Slab"): return "concrete"
	return ""
