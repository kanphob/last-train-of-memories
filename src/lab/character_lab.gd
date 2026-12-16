class_name CharacterLab
extends Node3D
## Review scene only; composes the existing studio and shared character presenter.
const ROSTER: CharacterRoster = preload("res://assets/characters/lab_roster.tres")
var character: CharacterPresentation
var dialogue: DialogueView
var playback := LabPlayback.new()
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
	expression = OptionButton.new()
	for text: String in ["neutral", "greeting", "curious", "concern"]: expression.add_item(text)
	column.add_child(expression)
	expression.item_selected.connect(func(index: int) -> void:
		character.face.expression = expression.get_item_text(index)
	)
	hair_button = CheckButton.new()
	hair_button.text = "Hair physics [F]"
	hair_button.button_pressed = true
	column.add_child(hair_button)
	hair_button.toggled.connect(_set_hair)
	var review := HBoxContainer.new()
	column.add_child(review)
	_button(review, "Rest pose", func() -> void: stop_motion_review(); playback.rest())
	_button(review, "Motion / hair test [P]", _toggle_review)
	status = _label(column, "")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 306
	_label(column, "ลากเมาส์ขวาหมุน · ล้อเมาส์ซูม", 13)

func select_character(index: int) -> void:
	if index < 0 or index >= roster.characters.size(): return
	stop_motion_review()
	var previous := playback.entry.duplicate()
	var was_playing := playback.playing
	var at := playback.time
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
	_set_hair(hair_button.button_pressed)
	character.face.expression = expression.get_item_text(expression.selected)
	if not previous.is_empty(): playback.select(previous, at, was_playing)
	_sync_timeline()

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
	playback.select(visible_entries[index])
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

func start_motion_review() -> void:
	playback.rest()
	$Studio.start_motion_review()
	$Studio.set_process(true)

func stop_motion_review() -> void:
	$Studio.stop_motion_review()
	$Studio.set_process(false)

func _toggle_review() -> void:
	if motion_review: stop_motion_review()
	else: start_motion_review()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x*.008
		pitch = clampf(pitch+event.relative.y*.006, .05, 1.0)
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
		character.animator.advance(minf(delta, .1))
	else:
		playback.tick(delta)
		var head := CinematicCamera.actor_head(character)
		var skeleton := character.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var mapping: Dictionary = character.model.get_meta("humanoid_bones")
		var hip := skeleton.global_transform*skeleton.get_bone_global_pose(skeleton.find_bone(mapping["hips"])).origin
		var foot := skeleton.global_transform*skeleton.get_bone_global_pose(skeleton.find_bone(mapping["leftFoot"])).origin
		var target := Vector3(hip.x, (head.y+.17+foot.y-.06)*.5, hip.z)
		target = target.lerp(head+Vector3.UP*.11, 1.0-smoothstep(1.5, 3.1, distance))
		var offset := Vector3(sin(yaw)*cos(pitch), sin(pitch), -cos(yaw)*cos(pitch))*distance
		var at := target+offset
		if hip.y-character.global_position.y < .6: at.y = maxf(at.y, head.y+.35)
		$Studio.camera.global_position = at
		$Studio.camera.look_at(target)
	_sync_timeline()
	play_button.text = "Pause" if playback.playing else "Play"
	time_label.text = "%.2f / %.2f s" % [playback.time, timeline.max_value]
	var label := str(playback.entry.get("label", "Idle"))
	status.text = "%s\n%d archive + %d game clips\n%s" % [character.definition.display_name, archive.size(), entries.size()-archive.size(), playback.error if not playback.error.is_empty() else label]
	if str(playback.entry.get("category", "")).begins_with("Paired"):
		status.text += "\nSingle actor preview; partner not staged"

func _sync_timeline() -> void:
	updating = true
	timeline.max_value = playback.animation.length if playback.animation != null else 0.0
	timeline.value = playback.time
	updating = false

func _label(parent: Node, text: String, size: int = 14) -> Label:
	var label := Label.new(); label.text = text; label.add_theme_font_size_override("font_size", size); parent.add_child(label); return label

func _button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new(); button.text = text; button.pressed.connect(callback); parent.add_child(button); return button
