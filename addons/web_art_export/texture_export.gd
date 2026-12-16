@tool
extends EditorExportPlugin
## Only compiler output changes. Native imports, original PNGs and VN art stay intact.
const STUDENT_ROOT: String = "res://assets/characters/custom_student/"
const MENGMENG_ROOT: String = "res://assets/characters/imported_student_02/"
const MAX_SIDE: int = 768

func _get_name() -> String:
	return "StudentWebTextures"

func _export_file(path: String, _type: String, features: PackedStringArray) -> void:
	if "web" not in features or (not path.begins_with(STUDENT_ROOT) and not path.begins_with(MENGMENG_ROOT)) or "/portraits/" in path:
		return
	if path.get_extension().to_lower() not in ["png", "jpg", "jpeg", "webp"]:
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
	var limit := 512 if "normal" in filename_lower or "specular" in filename_lower or "gloss" in filename_lower else MAX_SIDE
	if path.begins_with(MENGMENG_ROOT):
		limit = 384 if "normal" in filename_lower or "specular" in filename_lower or "gloss" in filename_lower else 512
	if "face_base" in filename_lower or "face_makeup" in filename_lower:
		limit = 1024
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
