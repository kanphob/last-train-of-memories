class_name CharacterLab
extends Node3D
## Review scene only; composes the existing studio and shared character presenter.
const ROSTER: CharacterRoster = preload("res://assets/characters/lab_roster.tres")
const MIN_ORBIT_PITCH := deg_to_rad(-65.0)
const MAX_ORBIT_PITCH := deg_to_rad(58.0)
const CAMERA_FLOOR_CLEARANCE := 0.12
var character: CharacterPresentation
var dialogue: DialogueView
var playback := LabPlayback.new()
var looks := LabLookPreview.new()
var wardrobe := LabWardrobePreview.new()
var roster: CharacterRoster = ROSTER
var archive: Array[Dictionary] = []
var entries: Array[Dictionary] = []
var visible_entries: Array[Dictionary] = []
var avatar_picker: OptionButton
var search: LineEdit
var category: OptionButton
var motions: ItemList
var timeline: HSlider
var status: Label
var time_label: Label
var play_button: Button
var loop_button: CheckButton
var hair_button: CheckButton
var expression: OptionButton
var expression_weight: HSlider
var pose_picker: OptionButton
var look_button: Button
var look_grid: GridContainer
var look_pickers: Dictionary[String, OptionButton] = {}
var look_labels: Dictionary[String, Label] = {}
var look_selections: Dictionary[StringName, Dictionary] = {}
var speed: SpinBox
var yaw: float = 0.0
var pitch: float = .12
var distance: float = 3.6
var updating: bool = false
var motion_review: bool:
	get: return $Studio.motion_review

func _ready() -> void:
	character = $Studio.character
	character.set_process(false)
	dialogue = $Studio.dialogue
	$Studio.set_process(false)
	$Studio.set_process_unhandled_input(false)
	$Studio.get_node("CanvasLayer/Help").hide()
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animations/lab/catalog.json"))
	archive.assign(catalog["clips"])
	looks.load_catalog()
	wardrobe.load_catalog()
	_build_ui()
	select_character(roster.characters.size()-1)

func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(330, 0)
	panel.anchor_bottom = 1.0
	panel.offset_bottom = -18
	$CanvasLayer.add_child(panel)
	panel.theme = Theme.new()
	panel.theme.default_font = preload("res://assets/fonts/NotoSansThai.ttf")
	panel.theme.default_font_size = 13
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_"+side, 12)
	panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	_label(column, "CHARACTER LAB", 22)
	avatar_picker = OptionButton.new()
	for definition: CharacterDefinition in roster.characters: avatar_picker.add_item(definition.display_name)
	column.add_child(avatar_picker)
	avatar_picker.item_selected.connect(select_character)
	_build_look_controls(column)
	search = LineEdit.new()
	search.placeholder_text = "ค้นหา animation / Search"
	column.add_child(search)
	search.text_changed.connect(func(_text: String) -> void: _filter())
	category = OptionButton.new()
	column.add_child(category)
	category.item_selected.connect(func(_index: int) -> void: _filter())
	motions = ItemList.new()
	motions.custom_minimum_size = Vector2(306, 145)
	motions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(motions)
	motions.item_selected.connect(_select_motion)
	timeline = HSlider.new()
	timeline.step = .01
	column.add_child(timeline)
	timeline.value_changed.connect(func(value: float) -> void:
		if not updating:
			playback.playing = false
			playback.seek(value)
	)
	time_label = _label(column, "0.00 / 0.00 s")
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	play_button = _button(buttons, "Play", _toggle_play)
	_button(buttons, "Stop", func() -> void: playback.stop())
	_button(buttons, "< 1f", func() -> void: _step(-1.0/30.0))
	_button(buttons, "1f >", func() -> void: _step(1.0/30.0))
	var tuning := HBoxContainer.new()
	column.add_child(tuning)
	loop_button = CheckButton.new()
	loop_button.text = "Loop"
	loop_button.button_pressed = true
	tuning.add_child(loop_button)
	loop_button.toggled.connect(func(value: bool) -> void: playback.loop = value)
	_label(tuning, "Speed")
	speed = SpinBox.new()
	speed.min_value = -2.0; speed.max_value = 2.0; speed.step = .1; speed.value = 1.0
	tuning.add_child(speed)
	speed.value_changed.connect(func(value: float) -> void:
		playback.speed = value
		if is_zero_approx(value): playback.playing = false
	)
	pose_picker = OptionButton.new()
	pose_picker.tooltip_text = "ท่าค้างจาก Luminestrial CutePosePack"
	pose_picker.add_item("CutePosePack — เลือกท่า")
	for pose_id: String in VamPoseBank.entries():
		pose_picker.add_item("Pose " + pose_id)
		pose_picker.set_item_metadata(pose_picker.item_count - 1, pose_id)
	column.add_child(pose_picker)
	pose_picker.item_selected.connect(_select_vam_pose)
	var face_row := HBoxContainer.new()
	column.add_child(face_row)
	expression = OptionButton.new()
	expression.tooltip_text = "สีหน้า / Facial expression"
	expression.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face_row.add_child(expression)
	expression.item_selected.connect(func(index: int) -> void:
		character.face.expression = expression.get_item_metadata(index)
	)
	expression_weight = HSlider.new()
	expression_weight.tooltip_text = "ความแรงของสีหน้า AshAuryn"
	expression_weight.max_value = 1.0
	expression_weight.step = 0.01
	expression_weight.value = 0.3
	expression_weight.custom_minimum_size.x = 74
	face_row.add_child(expression_weight)
	var amount := _label(face_row, "30%")
	expression_weight.value_changed.connect(func(value: float) -> void:
		character.face.expression_strength = value
		amount.text = "%d%%" % roundi(value * 100.0)
	)
	hair_button = CheckButton.new()
	hair_button.text = "Hair physics [F]"
	hair_button.button_pressed = true
	column.add_child(hair_button)
	hair_button.toggled.connect(_set_hair)
	var review := HBoxContainer.new()
	column.add_child(review)
	_button(review, "Rest pose", func() -> void: stop_motion_review(); playback.rest(); pose_picker.select(0))
	_button(review, "Motion / hair test [P]", _toggle_review)
	status = _label(column, "")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 306
	_label(column, "ลากเมาส์ขวาเพื่อหมุน ก้ม หรือเสย · ล้อเมาส์ซูม", 13)

func select_character(index: int) -> void:
	if index < 0 or index >= roster.characters.size(): return
	stop_motion_review()
	var previous := playback.entry.duplicate()
	var was_playing := playback.playing
	var at := playback.time
	var previous_expression := character.face.expression
	character.definition = roster.characters[index]
	character.conversation_active = false
	character.rebuild()
	playback.attach(character)
	avatar_picker.select(index)
	entries = playback.native_entries()
	for record: Dictionary in archive:
		var info := record.duplicate()
		info["kind"] = "archive"
		entries.append(info)
	category.clear(); category.add_item("All animations")
	var categories: Array[String] = []
	for info: Dictionary in entries:
		var key := str(info["category"])
		if key not in categories: categories.append(key)
	categories.sort()
	for key: String in categories: category.add_item(key)
	_filter()
	hair_button.disabled = character.model.find_children("SpringHair", "SkeletonModifier3D", true, false).is_empty()
	_bind_expressions(previous_expression)
	_bind_looks()
	_set_hair(hair_button.button_pressed)
	if not previous.is_empty(): playback.select(previous, at, was_playing)
	_sync_timeline()

func _build_look_controls(column: VBoxContainer) -> void:
	look_button = Button.new()
	look_button.text = "ปรับแต่งตัวละคร / Appearance"
	look_button.toggle_mode = true
	column.add_child(look_button)
	look_grid = GridContainer.new()
	look_grid.columns = 2
	column.add_child(look_grid)
	look_button.toggled.connect(func(value: bool) -> void: look_grid.visible = value and look_button.visible)
	var labels := LabWardrobePreview.LABELS.duplicate()
	labels.merge(LabLookPreview.LABELS)
	for kind: String in labels:
		look_labels[kind] = _label(look_grid, labels[kind])
		var picker := OptionButton.new()
		picker.fit_to_longest_item = false
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		look_grid.add_child(picker)
		look_pickers[kind] = picker
		picker.item_selected.connect(_select_look.bind(kind))

func _bind_looks() -> void:
	looks.attach(character.model)
	wardrobe.attach(character.model, character.definition.identity_id)
	var available := looks.can_preview() or not wardrobe.options("hair").is_empty() or not wardrobe.options("lashes").is_empty()
	look_button.visible = available
	look_grid.visible = available and look_button.button_pressed
	if not available:
		return
	var selection: Dictionary = look_selections.get(character.definition.identity_id, {})
	for kind: String in look_pickers:
		var picker := look_pickers[kind]
		var options := wardrobe.options(kind) if kind in LabWardrobePreview.PARTS else looks.options(kind)
		look_labels[kind].visible = not options.is_empty()
		picker.visible = not options.is_empty()
		picker.clear()
		var defaults := {"makeup":"ตามชุดผิว", "lashes":"ปิด", "hair_color":"สีตัวละคร"}
		picker.add_item(defaults.get(kind, "Original"))
		picker.set_item_metadata(0, "")
		if kind == "makeup":
			picker.add_item("ปิดเลเยอร์แต่งตา")
			picker.set_item_metadata(1, "none")
		var selected := 0
		for option: Dictionary in options:
			picker.add_item(option["label"])
			picker.set_item_metadata(picker.item_count - 1, option["id"])
			if selection.get(kind) == option["id"]:
				selected = picker.item_count - 1
		if kind == "makeup" and selection.get(kind) == "none":
			selected = 1
		picker.select(selected)
		if kind in LabWardrobePreview.PARTS:
			wardrobe.select(kind, picker.get_selected_metadata())
	looks.apply(selection)
	wardrobe.sync_arm_skin()

func _select_look(item: int, kind: String) -> void:
	var identity := character.definition.identity_id
	var selection: Dictionary = look_selections.get(identity, {})
	selection[kind] = look_pickers[kind].get_item_metadata(item)
	look_selections[identity] = selection
	if kind in LabWardrobePreview.PARTS:
		wardrobe.select(kind, selection[kind])
	else:
		looks.apply(selection)
		wardrobe.sync_arm_skin()

func _filter() -> void:
	motions.clear(); visible_entries.clear()
	var query := search.text.strip_edges().to_lower()
	var filter_category := category.get_item_text(category.selected) if category.selected > 0 else ""
	for info: Dictionary in entries:
		if not query.is_empty() and not str(info["label"]).to_lower().contains(query): continue
		if not filter_category.is_empty() and info["category"] != filter_category: continue
		visible_entries.append(info)
		motions.add_item(("Game | " if info["kind"] == "native" else "FBX | ")+str(info["label"]))

func _select_motion(index: int) -> void:
	if index < 0 or index >= visible_entries.size(): return
	stop_motion_review()
	pose_picker.select(0)
	playback.select(visible_entries[index])
	_sync_timeline()

func _bind_expressions(previous: String) -> void:
	expression.clear()
	var keys := PackedStringArray(["neutral", "greeting", "curious", "concern"])
	keys.append_array(character.face.imported_keys)
	for key: String in keys:
		var imported := key.begins_with("aa_")
		var label := key.trim_prefix("aa_").replace("_", " ").capitalize()
		expression.add_item("AA · " + label if imported else label)
		expression.set_item_metadata(expression.item_count - 1, key)
	var selected := maxi(keys.find(previous), 0)
	expression.select(selected)
	character.face.expression = keys[selected]
	character.face.expression_strength = expression_weight.value

func _select_vam_pose(index: int) -> void:
	if index == 0:
		playback.rest()
		return
	stop_motion_review()
	var id: String = pose_picker.get_item_metadata(index)
	motions.deselect_all()
	playback.select({"id": "vam_pose:" + id, "kind": "vam_pose", "pose_id": id, "label": "CutePosePack / Pose " + id}, 0.0, false)
	_sync_timeline()

func _toggle_play() -> void:
	if playback.entry.is_empty():
		if not visible_entries.is_empty(): motions.select(0); _select_motion(0)
	else: playback.toggle()

func _step(delta: float) -> void:
	playback.playing = false
	playback.seek(playback.time+delta)

func _set_hair(enabled: bool) -> void:
	for spring: Node in character.model.find_children("SpringHair", "SkeletonModifier3D", true, false): spring.set_simulation_enabled(enabled)
	wardrobe.set_hair_enabled(enabled)

func start_motion_review() -> void:
	playback.rest()
	pose_picker.select(0)
	$Studio.start_motion_review()

func stop_motion_review() -> void:
	$Studio.stop_motion_review()

func _toggle_review() -> void:
	if motion_review: stop_motion_review()
	else: start_motion_review()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		yaw -= event.relative.x*.008
		pitch = clampf(pitch + event.relative.y * .006, MIN_ORBIT_PITCH, MAX_ORBIT_PITCH)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: distance = maxf(.65, distance-.18)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: distance = minf(8.0, distance+.18)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_P: _toggle_review()
		elif event.physical_keycode == KEY_F: hair_button.button_pressed = not hair_button.button_pressed
		elif event.physical_keycode == KEY_SPACE: _toggle_play()

func _process(delta: float) -> void:
	if character == null: return
	character.face.update(delta, playback.playing and character.state == "talk", true)
	if motion_review:
		$Studio.advance_motion_review(delta)
		character.animator.advance(minf(delta, .1))
	else:
		playback.tick(delta)
	wardrobe.tick(delta)
	_update_camera()
	_sync_timeline()
	play_button.text = "Pause" if playback.playing else "Play"
	time_label.text = "%.2f / %.2f s" % [playback.time, timeline.max_value]
	var label := str(playback.entry.get("label", "Idle"))
	status.text = "%s\n%d archive + %d game clips\n%s" % [character.definition.display_name, archive.size(), entries.size()-archive.size(), playback.error if not playback.error.is_empty() else label]
	if str(playback.entry.get("category", "")).begins_with("Paired"):
		status.text += "\nSingle actor preview; partner not staged"

func _update_camera() -> void:
	var head := CinematicCamera.actor_head(character)
	var skeleton := character.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mapping: Dictionary = character.model.get_meta("humanoid_bones")
	var hip := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(mapping["hips"])).origin
	var foot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(mapping["leftFoot"])).origin
	var target := Vector3(hip.x, (head.y + .17 + foot.y - .06) * .5, hip.z)
	target = target.lerp(head + Vector3.UP * .11, 1.0 - smoothstep(1.5, 3.1, distance))
	var floor_y: float = $Studio.global_position.y + CAMERA_FLOOR_CLEARANCE
	target.y = maxf(target.y, $Studio.global_position.y)
	# Limit the downward part of the orbit at the floor while keeping zoom distance.
	var floor_pitch := asin(clampf((floor_y - target.y) / distance, -1.0, 1.0))
	var orbit_pitch := clampf(maxf(pitch, floor_pitch), MIN_ORBIT_PITCH, MAX_ORBIT_PITCH)
	var horizontal := distance * cos(orbit_pitch)
	var offset := Vector3(sin(yaw) * horizontal, sin(orbit_pitch) * distance, -cos(yaw) * horizontal)
	$Studio.camera.global_position = target + offset
	$Studio.camera.look_at(target)

func _sync_timeline() -> void:
	updating = true
	timeline.max_value = playback.animation.length if playback.animation != null else 0.0
	timeline.value = playback.time
	updating = false

func _label(parent: Node, text: String, size: int = 14) -> Label:
	var label := Label.new(); label.text = text; label.add_theme_font_size_override("font_size", size); parent.add_child(label); return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new(); button.text = text; button.pressed.connect(callback); parent.add_child(button); return button
