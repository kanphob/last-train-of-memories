extends RefCounted
## Offline surface binding from copied VAR images/settings; no package runtime.
const BASE: String = "res://assets/characters/custom_student/"
const SURFACE = preload("res://assets/characters/custom_student/shaders/source_surface.gdshader")
const OVERLAY = preload("res://assets/characters/custom_student/shaders/source_overlay.gdshader")

static func build(source: StandardMaterial3D, mesh_name: String, profile: Dictionary, base_dir: String = BASE) -> ShaderMaterial:
	var label := source.resource_name
	var skin := (mesh_name.begins_with("StudentBody") or mesh_name.begins_with("femalecustom")) and label != "StudentWaistLining"
	var hair := mesh_name in ["NewGuideHair", "NewLooseHair"]
	var overlay := mesh_name == "OriginalStockings" or mesh_name.begins_with("OriginalEye")
	var material := ShaderMaterial.new()
	material.shader = OVERLAY if overlay else SURFACE
	material.resource_name = label
	var record: Dictionary = profile.get("materials", {}).get(label, {})
	var settings: Dictionary = record.get("settings", {})
	var maps: Dictionary = record.get("maps", {}).duplicate()
	material.set_shader_parameter("surface_specular", clampf(float(settings.get("Specular Intensity", "2.5")) * 0.1, 0.0, 0.5))
	material.set_shader_parameter("surface_roughness", clampf(0.9 - float(settings.get("Gloss", "2.0")) * 0.07, 0.3, 0.9))
	material.set_shader_parameter("base_color", _color(settings.get("Diffuse Color", {}), source.albedo_color))
	material.set_shader_parameter("normal_strength", 0.3)
	if skin:
		var prefix := "face" if label.begins_with("Face-") or label.begins_with("Lips-") or label.begins_with("Nostrils-") else ("limbs" if label.begins_with("Legs-") or label.begins_with("Hands-") or label.begins_with("Feet-") or label.begins_with("Forearms-") or label.begins_with("Shoulders-") or label.begins_with("Finger") or label.begins_with("Toenail") else "torso")
		for pair: Array in [["diffuse", "Diffuse"], ["normal", "Normal"], ["specular", "Specular"], ["gloss", "Gloss"]]:
			var path: String = profile.get("body_maps", {}).get(prefix + str(pair[1]) + "Url", "")
			if not path.is_empty():
				maps[pair[0]] = path
		if label.begins_with("Face-") or label.begins_with("Lips-") or label.begins_with("Nostrils-"):
			var decal_path: String = profile.get("body_maps", {}).get("faceDecalUrl", "")
			if not decal_path.is_empty():
				maps["decal"] = decal_path
		if label.begins_with("Irises-") or label.begins_with("Pupils-") or label.begins_with("Sclera-") or label.begins_with("Lacrimals-"):
			maps.clear()
		if label.begins_with("Irises-"):
			var iris_color := Color(str(profile.get("appearance", {}).get("iris_color", "6b4028")))
			material.set_shader_parameter("base_color", iris_color)
			maps["normal"] = profile.get("iris_normal", "")
			if not str(profile.get("iris_base", "")).is_empty():
				maps["diffuse"] = str(profile.get("iris_base", ""))
		if label.begins_with("Sclera-"):
			var sclera_hsv: Dictionary = profile.get("body_settings", {}).get("sclera", {}).get("Diffuse Color", {})
			material.set_shader_parameter("base_color", _color(sclera_hsv, Color(0.92, 0.91, 0.91)))
		if label.begins_with("Gums-") or label.begins_with("Teeth-") or label.begins_with("InnerMouth-"):
			maps = {"diffuse": "textures/mouth.jpg"}
		if label.begins_with("Tongue-"):
			maps = {"diffuse": "textures/tongue.jpg"}
		material.set_shader_parameter("normal_strength", 0.22)
	if mesh_name == "OriginalBlouse":
		var appearance: Dictionary = profile.get("appearance", {})
		material.set_shader_parameter("normal_strength", float(appearance.get("blouse_normal_strength", 0.08)))
		material.set_shader_parameter("surface_roughness", float(appearance.get("blouse_roughness", 0.88)))
		material.set_shader_parameter("surface_specular", float(appearance.get("blouse_specular", 0.12)))
		maps.erase("gloss")
		maps.erase("specular")
	if hair:
		var hair_map: Dictionary = profile.get("hair_settings", {})
		var primary_id: String = str(profile.get("appearance", {}).get("primary_hair_id", ""))
		var hair_settings: Dictionary = {}
		if not primary_id.is_empty() and hair_map.has(primary_id):
			hair_settings = hair_map[primary_id]
		elif hair_map.has("Dnaddr:Lateral horsetail_01"):
			hair_settings = hair_map["Dnaddr:Lateral horsetail_01"]
		elif hair_map.has("Dnaddr:Bangs_0141"):
			hair_settings = hair_map["Dnaddr:Bangs_0141"]
		elif not hair_map.is_empty():
			hair_settings = hair_map.values()[0]
		var root_color := _color(hair_settings.get("rootColor", {}), Color("08080a")).lightened(0.006)
		var tip_color := _color(hair_settings.get("tipColor", {}), Color("16161a"))
		if tip_color.v > 0.35 and root_color.v < 0.05:
			root_color = root_color.lerp(tip_color, 0.28)
		if base_dir.begins_with("res://assets/characters/imported_student_02/"):
			root_color = root_color.darkened(0.12)
		var rolloff := clampf(float(hair_settings.get("colorRolloff", "1.0")), 1.0, 6.0)
		material.set_shader_parameter("use_hair_colors", true)
		material.set_shader_parameter("hair_root", root_color)
		material.set_shader_parameter("hair_tip", tip_color)
		material.set_shader_parameter("hair_rolloff", rolloff)
		material.set_shader_parameter("hair_fiber_detail", 0.8 if base_dir.begins_with("res://assets/characters/imported_student_02/") else 0.65)
		material.set_shader_parameter("surface_roughness", 0.68)
		material.set_shader_parameter("surface_specular", 0.28)
	for role: String in maps:
		if maps[role].is_empty():
			continue
		var parameter := "base" if role == "diffuse" else ("makeup" if role == "decal" else role)
		if material.shader == OVERLAY and role not in ["diffuse", "normal", "alpha"]:
			continue
		var relative: String = maps[role]
		var tex_path := relative if relative.begins_with("res://") else base_dir+relative
		assert(ResourceLoader.exists(tex_path), "Missing explicit source texture: "+tex_path)
		var texture := load(tex_path) as Texture2D
		assert(texture != null, "Unreadable source texture: "+tex_path)
		material.set_shader_parameter("use_" + parameter + "_texture", true)
		material.set_shader_parameter(parameter + "_texture", texture)
	if overlay:
		material.set_shader_parameter("alpha_bias", float(settings.get("Alpha Adjust", "0")))
		material.set_shader_parameter("opacity_limit", 0.88 if mesh_name == "OriginalStockings" else 0.7)
		material.set_shader_parameter("alpha_channel", Vector4(0, 0, 0, 1) if record.get("alpha_channel", "r") == "a" else Vector4(1, 0, 0, 0))
		if mesh_name == "OriginalEyeReflection":
			material.set_shader_parameter("surface_roughness", 0.12)
			material.set_shader_parameter("surface_specular", 0.85)
		material.render_priority = 2 if mesh_name.begins_with("OriginalEye") else 1
	material.set_meta("source_preset", profile["preset"])
	return material

static func _color(hsv: Dictionary, fallback: Color) -> Color:
	if hsv.is_empty():
		return fallback
	return Color.from_hsv(float(hsv.get("h", "0")), float(hsv.get("s", "0")), float(hsv.get("v", "1")))
