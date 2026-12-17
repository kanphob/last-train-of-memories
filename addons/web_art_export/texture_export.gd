@tool
extends EditorExportPlugin
## Only compiler output changes. Native imports, original PNGs and VN art stay intact.
const STUDENT_ROOT: String = "res://assets/characters/custom_student/"
const MENGMENG_ROOT: String = "res://assets/characters/imported_student_02/"
const MAX_SIDE: int = 384
var _used_maps: Dictionary[String, bool] = {}
var _maps_loaded: bool = false

func _remember(base: String, path: String) -> void:
	if path.is_empty(): return
	_used_maps[path if path.begins_with("res://") else base+path] = true

func _load_used_maps() -> void:
	if _maps_loaded: return
	_maps_loaded = true
	for base: String in [STUDENT_ROOT, MENGMENG_ROOT]:
		var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+"material_profile.json"))
		for path: String in profile.get("body_maps", {}).values(): _remember(base, path)
		_remember(base, str(profile.get("iris_normal", "")))
		_remember(base, "textures/mouth.jpg")
		_remember(base, "textures/tongue.jpg")
		for record: Dictionary in profile.get("materials", {}).values():
			for path: String in record.get("maps", {}).values(): _remember(base, path)

func _get_name() -> String:
	return "StudentWebTextures"

func _export_file(path: String, _type: String, features: PackedStringArray) -> void:
	if "web" not in features:
		return
	if path == STUDENT_ROOT + "portraits/expression_sheet_v1.png":
		skip()
		return
	if path.begins_with(DebugContent.EXPRESSION_FOLDER) and path.get_extension() == "png":
		# Package only the full-resolution sprites used in Scene 03.
		if path == DebugContent.EXPRESSION_PATH % "neutral":
			_export_scene_portrait(path)
			return
		for cue: Array in DebugContent.STORY_CUES.values():
			if path == DebugContent.EXPRESSION_PATH % cue[0]:
				_export_scene_portrait(path)
				return
		skip()
		return
	if (not path.begins_with(STUDENT_ROOT) and not path.begins_with(MENGMENG_ROOT)) or "/portraits/" in path:
		return
	if path.get_extension().to_lower() not in ["png", "jpg", "jpeg", "webp"]:
		return
	if "/textures/" in path:
		_load_used_maps()
		if not _used_maps.has(path):
			skip()
			return
	var texture := load(path) as Texture2D
	if texture == null:
		return
	var image := texture.get_image()
	if image == null:
		return
	if image.is_compressed() and image.decompress() != OK:
		return
	var largest := maxi(image.get_width(), image.get_height())
	var filename_lower := path.get_file().to_lower()
	var limit := 256 if "normal" in filename_lower or "specular" in filename_lower or "gloss" in filename_lower else MAX_SIDE
	if path.begins_with(MENGMENG_ROOT):
		limit = 256 if "normal" in filename_lower or "specular" in filename_lower or "gloss" in filename_lower else 384
	if filename_lower.begins_with("originalbra_") or filename_lower.begins_with("originalunderwear_"):
		# These layers sit beneath opaque school clothes. One shared Web copy is
		# sufficient for both students; keep their native/source maps untouched.
		limit = 256 if "normal" in filename_lower or "specular" in filename_lower or "gloss" in filename_lower else 384
	if filename_lower.begins_with("face_"):
		limit = 384 if "specular" in filename_lower or "gloss" in filename_lower else 768
	if filename_lower in ["mouth.jpg", "tongue.jpg"]:
		limit = 384
	if "face_base" in filename_lower or "face_makeup" in filename_lower:
		limit = 2048
	if largest > limit:
		var ratio := float(limit) / largest
		image.resize(maxi(1, roundi(image.get_width() * ratio)), maxi(1, roundi(image.get_height() * ratio)), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	# Native compressed .res files are separate/remapped so scenes do not inline
	# duplicate ImageTextures. Keep all original import/source paths unchanged.
	var filename := path.sha256_text() + ".res"
	var cache := "res://.godot/web_student_textures/"
	DirAccess.make_dir_recursive_absolute(cache)
	var temporary := cache + filename
	if ResourceSaver.save(ImageTexture.create_from_image(image), temporary, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Web texture conversion failed: " + path)
		return
	add_file("res://web_student_textures/" + filename, FileAccess.get_file_as_bytes(temporary), true)

func _export_scene_portrait(path: String) -> void:
	var source := load(path) as Texture2D
	var image := source.get_image()
	var portrait := PortableCompressedTexture2D.new()
	portrait.set_keep_compressed_buffer(true)
	portrait.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.94)
	var cache := "res://.godot/web_student_portraits/"
	DirAccess.make_dir_recursive_absolute(cache)
	var filename := path.sha256_text() + ".res"
	var temporary := cache + filename
	if ResourceSaver.save(portrait, temporary, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Web portrait conversion failed: " + path)
		return
	add_file("res://web_student_portraits/" + filename, FileAccess.get_file_as_bytes(temporary), true)
