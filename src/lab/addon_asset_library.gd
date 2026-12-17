class_name AddonAssetLibrary
extends Node3D
## Local art review and source catalog. No session or package scripts are started.
signal back_requested
const ROOT := AddonTexturePalette.ROOT
var packages: Array = []
var visible_packages: Array = []
var scenes: Array = []
var source_folder := ""
var search: LineEdit
var listing: ItemList
var image_listing: ItemList
var information: Label
var scene_picker: OptionButton
var preview: TextureRect
var preview_texture: Texture2D
var scene_root: Node3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.12

func _ready() -> void:
	var catalog := "res://assets/library/var/addonpackages_catalog.json"
	if FileAccess.file_exists(catalog):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(catalog))
		if data is Dictionary:
			packages = data.get("packages", [])
			source_folder = data.get("source", "")
	if FileAccess.file_exists(ROOT + "scenes.json"):
		var installed_scenes: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "scenes.json"))
		if installed_scenes is Array:
			scenes = installed_scenes
	_build_ui()
	camera = Camera3D.new()
	camera.name = "AssetReviewCamera"
	camera.near = 0.05
	camera.far = 2500.0
	camera.fov = 64.0
	add_child(camera)
	camera.make_current()
	_filter("")
	select_scene(0)

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(16,16)
	panel.custom_minimum_size.x = 340
	panel.anchor_bottom = 1.0
	panel.offset_bottom = -16
	panel.theme = Theme.new()
	panel.theme.default_font = preload("res://assets/fonts/NotoSansThai.ttf")
	panel.theme.default_font_size = 13
	canvas.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 320
	panel.add_child(column)
	var title := Label.new()
	title.text = "MAP LAB • %d แพ็ก" % packages.size()
	column.add_child(title)
	scene_picker = OptionButton.new()
	scene_picker.fit_to_longest_item = false
	scene_picker.add_item("ลานโรงเรียน • ZRSX textures")
	for scene: Dictionary in scenes:
		scene_picker.add_item(String(scene["id"]).replace("_", " ").capitalize())
	column.add_child(scene_picker)
	scene_picker.item_selected.connect(select_scene)
	search = LineEdit.new()
	search.placeholder_text = "ค้นหาแพ็ก / ผู้สร้าง / ประเภท"
	column.add_child(search)
	search.text_changed.connect(_filter)
	listing = ItemList.new()
	listing.custom_minimum_size.y = 220
	listing.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(listing)
	listing.item_selected.connect(_select_package)
	information = Label.new()
	information.custom_minimum_size.x = 320
	information.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(information)
	image_listing = ItemList.new()
	image_listing.custom_minimum_size.y = 125
	column.add_child(image_listing)
	image_listing.item_selected.connect(_select_image)
	var controls := Label.new()
	controls.text = "เมาส์ขวาลากหมุน • WASD เคลื่อนกล้อง\nQ/E ลง/ขึ้น • Shift เร็ว • Home จัดมุมใหม่"
	column.add_child(controls)
	var back := Button.new()
	back.text = "กลับเมนู"
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.position = Vector2(-180,16)
	back.size = Vector2(160,40)
	canvas.add_child(back)
	back.pressed.connect(func() -> void: back_requested.emit())
	preview = TextureRect.new()
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.offset_left = 380
	preview.offset_top = 75
	preview.offset_right = -24
	preview.offset_bottom = -60
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.hide()
	canvas.add_child(preview)
	var close_image := Button.new()
	close_image.text = "กลับดูฉาก"
	close_image.position = Vector2(380, 18)
	close_image.size = Vector2(140, 40)
	canvas.add_child(close_image)
	close_image.pressed.connect(func() -> void: preview.hide(); preview.texture = null)

func _filter(text: String) -> void:
	listing.clear()
	visible_packages.clear()
	for package: Dictionary in packages:
		if not text.is_empty() and not (str(package["name"]) + " " + str(package.get("kind", ""))).to_lower().contains(text.to_lower()):
			continue
		visible_packages.append(package)
		listing.add_item(str(package.get("kind", "")) + " | " + str(package["name"]))

func _select_package(index: int) -> void:
	var package: Dictionary = visible_packages[index]
	var images: Array = package.get("images", [])
	image_listing.clear()
	for image: String in images:
		image_listing.add_item(image.get_file())
	var converted := scenes.any(func(scene: Dictionary) -> bool: return scene["package"] == package["name"])
	var status := "แพ็กต้นทาง • ยังไม่มีฉากที่แปลงใน Godot"
	if not images.is_empty():
		status = "Texture เปิดดูได้จากรายการด้านล่าง"
	if converted:
		status = "เปิดฉากได้จากรายการด้านบน"
	information.text = "%s\n%s • %s\n%d textures • %d bundles\n%s" % [package["name"], package.get("creator", ""), package.get("license", ""), images.size(), package.get("bundles", 0), status]

func _select_image(index: int) -> void:
	if listing.get_selected_items().is_empty():
		return
	var package: Dictionary = visible_packages[listing.get_selected_items()[0]]
	var archive := ZIPReader.new()
	var path := source_folder.path_join(str(package["name"]))
	if archive.open(path) != OK:
		information.text = "หาไฟล์ต้นทางไม่พบ\n" + path
		return
	var member: String = package["images"][index]
	var bytes := archive.read_file(member)
	archive.close()
	var image := Image.new()
	var result := ERR_FILE_UNRECOGNIZED
	match member.get_extension().to_lower():
		"png": result = image.load_png_from_buffer(bytes)
		"jpg", "jpeg": result = image.load_jpg_from_buffer(bytes)
		"webp": result = image.load_webp_from_buffer(bytes)
	if result != OK:
		information.text = "เปิดภาพชนิดนี้ในตัวพรีวิวไม่ได้\n" + member
		return
	var largest := maxi(image.get_width(), image.get_height())
	if largest > 2048:
		var ratio := 2048.0/largest
		image.resize(roundi(image.get_width()*ratio), roundi(image.get_height()*ratio), Image.INTERPOLATE_BILINEAR)
	preview_texture = ImageTexture.create_from_image(image)
	preview.texture = preview_texture
	preview.show()

func select_scene(index: int) -> void:
	preview.hide()
	var next: Node3D
	if index == 0:
		next = load("res://scenes/world/school_courtyard.tscn").instantiate() as Node3D
		AddonTexturePalette.apply(next)
	else:
		var record: Dictionary = scenes[index-1]
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(ROOT + str(record["file"]), state) != OK:
			information.text = "อ่านไฟล์ฉากไม่สำเร็จ"
			return
		next = document.generate_scene(state) as Node3D
		_add_morning_light(next)
	if scene_root != null:
		remove_child(scene_root)
		scene_root.queue_free()
	scene_root = next
	add_child(scene_root)
	camera.make_current()
	frame_scene()

func _add_morning_light(scene: Node3D) -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("7aafe0")
	sky.sky_horizon_color = Color("e2edf8")
	world.environment.sky.sky_material = sky
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("d8e5ef")
	world.environment.ambient_light_energy = .7
	scene.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-35,0)
	sun.light_color = Color("fff1db")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	scene.add_child(sun)

func frame_scene() -> void:
	var combined := AABB()
	var first := true
	for node: Node in scene_root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var bounds := mesh.global_transform * mesh.get_aabb()
		combined = bounds if first else combined.merge(bounds)
		first = false
	if first:
		return
	var middle := combined.get_center()
	if scene_root.find_child("Grounds", true, false) != null:
		var distance := maxf(combined.size.x, combined.size.z) * .65
		camera.global_position = middle + Vector3(distance*.5, maxf(2,distance*.3), distance)
		camera.look_at(middle)
	else:
		camera.global_position = Vector3(middle.x-combined.size.x*.28, 1.65, middle.z+combined.size.z*.32)
		camera.look_at(Vector3(middle.x+combined.size.x*.12, 1.5, middle.z-combined.size.z*.25))
	yaw = camera.rotation.y
	pitch = camera.rotation.x

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		yaw -= event.relative.x*.005
		pitch = clampf(pitch-event.relative.y*.005,-1.5,1.5)
		camera.rotation = Vector3(pitch,yaw,0)
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_HOME:
		frame_scene()

func _process(delta: float) -> void:
	if not is_instance_valid(camera) or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var direction := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q)), float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	camera.position += camera.basis * direction.limit_length() * delta * (12.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.0)
