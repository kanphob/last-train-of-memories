class_name LabWardrobePreview
extends RefCounted
## Local geometry swaps on the live actor. The original rig and meshes stay available.
const ROOT := LabLookPreview.ROOT
const SURFACE := preload("res://assets/characters/custom_student/shaders/source_surface.gdshader")
const PARTS: Array[String] = ["hair", "hair_color", "lashes", "blouse", "skirt", "socks"]
const LABELS := {"hair": "ทรงผม", "hair_color": "สีผม", "lashes": "ขนตา", "blouse": "เสื้อ", "skirt": "กระโปรง", "socks": "ถุงเท้า"}
const ORIGINALS := {"hair": ["NewGuideHair", "NewLooseHair"], "blouse": ["OriginalBlouse", "OriginalRibbon"], "skirt": ["OriginalSkirt"], "socks": ["OriginalStockings"]}
const PALETTES := {
	"black": [Color("17141a"), Color("322c36")],
	"brown": [Color("452822"), Color("754638")],
	"rose": [Color("a55d72"), Color("e399ae")],
}

var _catalog: Dictionary = {}
var _model: Node3D
var _skeleton: Skeleton3D
var _identity: StringName
var _head: String
var _installed: Dictionary[String, Node3D] = {}
var _active_ids: Dictionary[String, String] = {}
var _hair_material: ShaderMaterial
var _hair_anchor: BoneAttachment3D
var _source_colors: Array = []
var _palette := ""
var _hair_enabled := true
var _last_head: Transform3D
var _sway := Vector3.ZERO
var _sway_velocity := Vector3.ZERO

func load_catalog() -> void:
	if FileAccess.file_exists(ROOT + "wardrobe.json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "wardrobe.json"))
		if data is Dictionary:
			_catalog = data

func attach(model: Node3D, identity: StringName) -> void:
	_installed.clear()
	_active_ids.clear()
	_model = model
	_identity = identity
	_hair_material = null
	_hair_anchor = null
	_skeleton = null
	_palette = ""
	if model.get_meta("independent_rig", false):
		_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_head = model.get_meta("humanoid_bones")["head"]

func options(part: String) -> Array:
	if _skeleton == null:
		return []
	if part == "hair_color":
		if options("hair").is_empty():
			return []
		return [{"id": "source", "label": "สีตามแพ็ก"}, {"id": "black", "label": "ดำ"}, {"id": "brown", "label": "น้ำตาลเกาลัด"}, {"id": "rose", "label": "ชมพูกุหลาบ"}]
	return _catalog.get(part, []).filter(func(record: Dictionary) -> bool: return record["models"].has(String(_identity)))

func select(part: String, id: String) -> void:
	if _skeleton == null:
		return
	if part == "hair_color":
		_palette = id
		_apply_hair_color()
		return
	if id == _active_ids.get(part, ""):
		return
	var asset: Node3D
	var info: Dictionary = {}
	if not id.is_empty():
		for record: Dictionary in options(part):
			if record["id"] == id:
				info = record["models"][String(_identity)]
				break
		if info.is_empty():
			return
		asset = _load_model(info["file"])
		if asset == null:
			return
	var next: Node3D
	if asset != null:
		if part in ["hair", "lashes"]:
			next = _attach_to_head(asset, part, info)
		else:
			next = _attach_clothes(asset)
			asset.free()
			if next == null:
				return
	if _installed.has(part) and is_instance_valid(_installed[part]):
		_installed[part].hide()
		_installed[part].queue_free()
	_installed[part] = next
	_active_ids[part] = id
	if part == "hair" and next == null:
		_hair_anchor = null
		_hair_material = null
	for node_name: String in ORIGINALS.get(part, []):
		var original := _model.find_child(node_name, true, false) as Node3D
		if original != null:
			original.visible = next == null
	if part == "blouse":
		sync_arm_skin()

func _load_model(relative: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ROOT + relative, state) != OK:
		push_warning("Character Lab could not load wardrobe model: " + relative)
		return null
	return document.generate_scene(state) as Node3D

func _attach_to_head(asset: Node3D, part: String, info: Dictionary) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = "LabHairAttachment" if part == "hair" else "LabLashesAttachment"
	attachment.bone_name = _head
	_skeleton.add_child(attachment)
	asset.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone(_head)).affine_inverse() * asset.transform
	attachment.add_child(asset)
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("use_hair_colors", part == "hair")
	material.set_shader_parameter("base_color", Color("190e16"))
	material.set_shader_parameter("surface_roughness", .63)
	material.set_shader_parameter("surface_specular", .27)
	material.set_shader_parameter("hair_fiber_detail", .8)
	material.set_shader_parameter("hair_rolloff", 2.0)
	if asset is MeshInstance3D:
		asset.material_override = material
	for mesh: Node in asset.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	if part == "hair":
		_hair_material = material
		_hair_anchor = attachment
		_source_colors = info["colors"]
		reset_motion()
		_apply_hair_color()
	return attachment

func _attach_clothes(asset: Node3D) -> Node3D:
	var source_rigs := asset.find_children("*", "Skeleton3D", true, false)
	if source_rigs.is_empty():
		return null
	var source_rig := source_rigs[0] as Skeleton3D
	var layer := Node3D.new()
	layer.name = "LabWardrobeLayer"
	_skeleton.add_child(layer)
	for node: Node in asset.find_children("*", "MeshInstance3D", true, false):
		var source := node as MeshInstance3D
		if source.skin == null:
			continue
		var skin := source.skin.duplicate() as Skin
		var compatible := true
		for index in range(skin.get_bind_count()):
			var bone := skin.get_bind_name(index)
			if bone.is_empty():
				var source_index := skin.get_bind_bone(index)
				if source_index >= 0 and source_index < source_rig.get_bone_count():
					bone = source_rig.get_bone_name(source_index)
			if _skeleton.find_bone(bone) < 0:
				compatible = false
				break
			skin.set_bind_name(index, bone)
		if not compatible:
			layer.queue_free()
			return null
		var mesh := MeshInstance3D.new()
		mesh.name = source.name
		mesh.mesh = source.mesh
		mesh.skin = skin
		mesh.transform = source.transform
		layer.add_child(mesh)
		mesh.skeleton = mesh.get_path_to(_skeleton)
	if layer.get_child_count() == 0:
		layer.queue_free()
		return null
	return layer

func sync_arm_skin() -> void:
	var blouse: Node3D = _installed.get("blouse")
	if not is_instance_valid(blouse):
		return
	var arms := blouse.find_child("LabArmSkin*", true, false) as MeshInstance3D
	if arms == null:
		return
	var body := _model.find_child("StudentBody*", true, false) as MeshInstance3D
	for i in range(body.get_surface_override_material_count()):
		var current := body.get_active_material(i)
		if current != null and current.resource_name.begins_with("Forearms-"):
			arms.material_override = current
			return

func _apply_hair_color() -> void:
	if _hair_material == null:
		return
	var colors: Array = PALETTES.get(_palette, [])
	if colors.is_empty() and _palette == "source":
		for tone: Array in _source_colors:
			colors.append(Color(tone[0], tone[1], tone[2]))
	if colors.is_empty():
		var original := _model.find_child("NewGuideHair", true, false) as MeshInstance3D
		var actual := original.get_active_material(0) as ShaderMaterial if original != null else null
		colors = PALETTES["black"] if actual == null else [actual.get_shader_parameter("hair_root"), actual.get_shader_parameter("hair_tip")]
	_hair_material.set_shader_parameter("hair_root", colors[0])
	_hair_material.set_shader_parameter("hair_tip", colors[1])

func set_hair_enabled(enabled: bool) -> void:
	_hair_enabled = enabled
	reset_motion()

func reset_motion() -> void:
	_sway = Vector3.ZERO
	_sway_velocity = Vector3.ZERO
	if is_instance_valid(_hair_anchor):
		_last_head = _hair_anchor.global_transform
		_hair_material.set_shader_parameter("lab_hair_sway", Vector3.ZERO)

func tick(delta: float) -> void:
	if not _hair_enabled or not is_instance_valid(_hair_anchor) or delta <= 0.0:
		return
	var head := _hair_anchor.global_transform
	var travel := head.origin - _last_head.origin
	if travel.length() > .8 or delta > .2:
		reset_motion()
		return
	var rotation_change := head.basis.z.normalized() - _last_head.basis.z.normalized()
	var world_lag := -(travel * .020 + rotation_change * .004) / delta
	var head_frame := head * _skeleton.get_bone_global_rest(_skeleton.find_bone(_head)).affine_inverse()
	var goal := (head_frame.basis.inverse() * world_lag).limit_length(.045)
	var step := minf(delta, .04)
	_sway_velocity += ((goal - _sway) * 110.0 - _sway_velocity * 14.0) * step
	_sway = (_sway + _sway_velocity * step).limit_length(.05)
	_hair_material.set_shader_parameter("lab_hair_sway", _sway)
	_last_head = head
