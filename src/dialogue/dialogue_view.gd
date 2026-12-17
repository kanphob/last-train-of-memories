class_name DialogueView
extends Control
## Entirely local visual novel presentation; the host authorizes opening it.
signal opened
signal closed
signal performance_changed(speaker_role: int)
## Reading keeps the last speaker framed; choices/narration request a wide shot.
signal shot_requested(speaker_role: int)
signal facial_cue(speaker_role: int, expression: String)
signal choice_selected(choice_id: StringName)
signal completed(conversation_id: StringName)
signal event_reached(event_id: StringName)
var active: bool = false
var transitioning: bool = false
var conversation: DialogueConversation
var line_index: int = -1
var background: TextureRect
var portrait: TextureRect
var tint: ColorRect
var vn_presentation: bool = false
var presentation_initialized: bool = false
var speaker: Label
var location: Label
var body: RichTextLabel
var choices: VBoxContainer
var next_button: Button
var close_button: Button
var touch_layout := false
var panel: PanelContainer
var column: VBoxContainer
var hint: Label
var transition: Tween
var presentation_transition: Tween
var portrait_transition: Tween
var portrait_target: Texture2D
var reveal: float = 0.0
var speaking_role: int = DialogueEntry.Speaker.NONE
var framing_role: int = -2
var player_display_name: String = "คุณ"
## Give the camera time to arrive before a short line finishes performing.
@export_range(0.0, 5.0, 0.1) var minimum_speech_seconds: float = 2.2
var speech_remaining: float = 0.0
var choice_pause_remaining: float = 0.0
var choice_pause_started: bool = false
var choice_last_tick: int = 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	var thai_font := SystemFont.new()
	thai_font.font_names = PackedStringArray(["Leelawadee UI", "Tahoma", "Noto Sans Thai", "Noto Sans"])
	theme = Theme.new()
	theme.default_font = preload("res://assets/fonts/NotoSansThai.ttf") if OS.has_feature("web") else thai_font
	background = _image(Vector2.ZERO, Vector2.ONE)
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tint = ColorRect.new()
	tint.color = Color(0.12, 0.10, 0.16, 0.25)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
	portrait = _image(Vector2(0.42, 0.02), Vector2(0.94, 1.0))
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	location = Label.new()
	location.position = Vector2(38, 30)
	location.add_theme_font_size_override("font_size", 16)
	location.add_theme_color_override("font_shadow_color", Color.BLACK)
	location.add_theme_constant_override("shadow_offset_y", 2)
	add_child(location)
	panel = PanelContainer.new()
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.anchor_left = 0.07
	panel.anchor_right = 0.93
	panel.anchor_top = 0.70
	panel.anchor_bottom = 0.96
	panel.add_theme_stylebox_override("panel", _style(Color("fcf1df"), Color("bda080")))
	add_child(panel)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	speaker = Label.new()
	speaker.add_theme_font_size_override("font_size", 20)
	speaker.add_theme_color_override("font_color", Color("8a495a"))
	column.add_child(speaker)
	body = RichTextLabel.new()
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size.y = 65
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("normal_font_size", 25)
	body.add_theme_color_override("default_color", Color("473b3d"))
	column.add_child(body)
	choices = VBoxContainer.new()
	choices.add_theme_constant_override("separation", 6)
	column.add_child(choices)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	hint = Label.new()
	hint.text = "E / Enter / คลิก เพื่ออ่านต่อ   ·   Esc กลับเข้าเกม"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("89756b"))
	footer.add_child(hint)
	next_button = Button.new()
	next_button.text = "อ่านต่อ  >" if OS.has_feature("web") else "อ่านต่อ  ▾"
	_decorate_button(next_button, true)
	next_button.pressed.connect(advance)
	footer.add_child(next_button)
	close_button = Button.new()
	close_button.text = "ปิด"
	_decorate_button(close_button)
	close_button.pressed.connect(close)
	footer.add_child(close_button)
	close_button.hide()
	hide()

func enable_touch_layout() -> void:
	touch_layout = true
	hint.hide()
	next_button.custom_minimum_size = Vector2(126, 58)
	close_button.custom_minimum_size = Vector2(70, 58)
	if active:
		close_button.visible = conversation.allow_cancel

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 18
	style.content_margin_bottom = 16
	style.shadow_color = Color(0, 0, 0, 0.2)
	style.shadow_size = 12
	return style

func _decorate_button(button: Button, primary: bool = false) -> void:
	var fill := Color("8a495a") if primary else Color("fffaf0")
	var normal := _style(fill, Color("bb9571"))
	normal.set_corner_radius_all(8)
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7
	normal.shadow_size = 0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.08)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", Color.WHITE if primary else Color("57433a"))
	button.add_theme_color_override("font_hover_color", Color.WHITE if primary else Color("57433a"))
	button.add_theme_font_size_override("font_size", 16 if primary else 17)

func _image(start: Vector2, end: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.anchor_left = start.x
	image.anchor_top = start.y
	image.anchor_right = end.x
	image.anchor_bottom = end.y
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
	return image

func begin(data: DialogueConversation) -> void:
	if active or data == null or data.entries.is_empty():
		return
	conversation = data
	background.texture = null if data.live_background else data.background
	background.visible = not data.live_background and data.background != null
	portrait.texture = null
	portrait_target = null
	portrait.self_modulate.a = 1.0
	portrait.hide()
	portrait.anchor_left = 0.73 if data.compact_portrait else 0.42
	if touch_layout and get_viewport_rect().size.x < get_viewport_rect().size.y:
		portrait.anchor_left = 0.44
	portrait.anchor_right = 1.0 if data.compact_portrait else 0.94
	portrait.anchor_top = 0.08 if data.compact_portrait else 0.02
	portrait.anchor_bottom = 0.70 if data.compact_portrait else 1.0
	speaker.text = data.speaker_name
	location.text = data.location_name
	hint.text = "E / Enter / คลิก เพื่ออ่านต่อ   ·   Esc กลับเข้าเกม" if data.allow_cancel else "E / Enter / คลิก อ่านต่อ   ·   ออกจากฉากด้านบน (ยังไม่ได้รับไอเทม)"
	close_button.visible = touch_layout and data.allow_cancel
	active = true
	presentation_initialized = false
	framing_role = -2
	transitioning = true
	modulate.a = 0.0
	show()
	_show_line(0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	opened.emit()
	transition = create_tween()
	transition.tween_property(self, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_SINE)
	transition.tween_callback(func() -> void:
		transitioning = false
		_set_performer(conversation.entries[line_index].speaker_role)
	)

func _show_line(index: int) -> void:
	if index < 0 or index >= conversation.entries.size():
		close()
		return
	line_index = index
	var entry := conversation.entries[index]
	speech_remaining = clampf(float(entry.text.length()) * 0.065, minimum_speech_seconds, 8.0) if entry.speaker_role != DialogueEntry.Speaker.NONE else 0.0
	choice_pause_remaining = conversation.choice_pause_seconds if not entry.choices.is_empty() else 0.0
	choice_pause_started = false
	speaker.text = player_display_name if entry.speaker_role == DialogueEntry.Speaker.PLAYER else (entry.speaker_name if not entry.speaker_name.is_empty() else conversation.speaker_name)
	if entry.speaker_role == DialogueEntry.Speaker.NONE:
		speaker.text = entry.speaker_name
	panel.anchor_top = 0.70 if entry.choices.is_empty() else maxf(0.30, 0.73 - 0.07 * entry.choices.size())
	body.text = entry.text
	body.visible_characters = 0
	reveal = 0.0
	for child: Node in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	for text: String in entry.choices:
		var button := Button.new()
		button.text = text
		_decorate_button(button)
		button.custom_minimum_size.y = 56 if touch_layout else 34
		var target: int = entry.choices[text]
		button.pressed.connect(func() -> void: choose(target))
		choices.add_child(button)
	choices.hide()
	next_button.show()
	_set_portrait(conversation.portrait_for(entry) if entry.speaker_role == DialogueEntry.Speaker.NPC else null)
	var facial_expression := entry.facial_expression if not entry.facial_expression.is_empty() else entry.portrait_expression
	facial_cue.emit(entry.speaker_role, facial_expression)
	_update_presentation(entry.speaker_role, false)
	if not transitioning:
		_set_performer(entry.speaker_role)
	if not entry.event_id.is_empty():
		event_reached.emit(entry.event_id)

func choose(target: int) -> void:
	if not active or transitioning or target not in conversation.entries[line_index].choices.values():
		return
	if conversation.choice_pause_seconds > 0.0 and not choices.visible:
		return
	var entry := conversation.entries[line_index]
	for label: String in entry.choices:
		if entry.choices[label] == target and entry.choice_ids.has(label):
			choice_selected.emit(entry.choice_ids[label])
			break
	_show_line(target)

func advance() -> void:
	if not active or transitioning:
		return
	if body.visible_characters < body.get_total_character_count():
		body.visible_characters = body.get_total_character_count()
		reveal = float(body.visible_characters)
		speech_remaining = 0.0
		_update_choices()
		return
	var entry := conversation.entries[line_index]
	if not entry.choices.is_empty() and speech_remaining > 0.0:
		speech_remaining = 0.0
		_update_choices()
		return
	if entry.choices.is_empty():
		if entry.next_line < 0:
			completed.emit(conversation.conversation_id)
			close()
		else:
			_show_line(entry.next_line)

func _process(delta: float) -> void:
	if not active or transitioning:
		return
	# A model/shader upload must not consume the entire spoken beat at once.
	var step := minf(delta, 0.1)
	speech_remaining = maxf(0.0, speech_remaining - step)
	if body.visible_characters < body.get_total_character_count():
		reveal += 42.0 * step
		body.visible_characters = mini(body.get_total_character_count(), int(reveal))
	if choice_pause_started and choice_pause_remaining > 0.0:
		var now := Time.get_ticks_msec()
		var choice_step := clampf((now-choice_last_tick)/1000.0, 0.0, 0.1)
		choice_last_tick = now
		choice_pause_remaining = maxf(0.0, choice_pause_remaining - choice_step)
	_update_choices()

func _update_choices() -> void:
	var has_choices: bool = not conversation.entries[line_index].choices.is_empty()
	var revealed: bool = body.visible_characters >= body.get_total_character_count()
	var question_finished: bool = has_choices and revealed and (conversation.choice_pause_seconds <= 0.0 or speech_remaining <= 0.0)
	if question_finished and choice_pause_remaining > 0.0 and not choice_pause_started:
		choice_pause_started = true
		choice_last_tick = Time.get_ticks_msec()
	choices.visible = question_finished and choice_pause_remaining <= 0.0
	next_button.visible = not question_finished
	_update_presentation(conversation.entries[line_index].speaker_role, question_finished)
	if revealed and (question_finished or speech_remaining <= 0.0):
		_set_performer(DialogueEntry.Speaker.NONE)

func _set_portrait(texture: Texture2D) -> void:
	if portrait_transition != null and portrait_transition.is_running():
		portrait_transition.kill()
	portrait_target = texture
	portrait.self_modulate.a = 1.0
	if portrait.texture == texture:
		return
	if not portrait.visible or not vn_presentation or texture == null:
		portrait.texture = texture
		return
	# Image fades use self_modulate; the VN/plain-mode fade owns modulate.
	portrait_transition = create_tween()
	portrait_transition.tween_property(portrait, "self_modulate:a", 0.0, 0.08)
	portrait_transition.tween_callback(func() -> void: portrait.texture = texture)
	portrait_transition.tween_property(portrait, "self_modulate:a", 1.0, 0.12)

func _update_presentation(role: int, choosing: bool) -> void:
	var requested_role := DialogueEntry.Speaker.NONE if choosing else role
	if framing_role != requested_role:
		framing_role = requested_role
		shot_requested.emit(framing_role)
	var use_vn := role == DialogueEntry.Speaker.NPC and not choosing and portrait_target != null
	var changed := not presentation_initialized or vn_presentation != use_vn
	presentation_initialized = true
	vn_presentation = use_vn
	# Keep the conversation/input lock alive; only switch its local presentation.
	background.visible = use_vn and not conversation.live_background and conversation.background != null
	location.visible = use_vn
	panel.anchor_left = 0.07 if use_vn else 0.12
	panel.anchor_right = 0.93 if use_vn else 0.88
	var count := conversation.entries[line_index].choices.size()
	panel.anchor_top = (0.70 if use_vn else 0.78) if count == 0 else maxf(0.30, 0.73 - 0.07 * count)
	if not changed:
		return
	if presentation_transition != null and presentation_transition.is_running():
		presentation_transition.kill()
	var style := _style(Color("fcf1df"), Color("bda080")) if use_vn else _style(Color(0.04, 0.05, 0.07, 0.74), Color.TRANSPARENT)
	if not use_vn:
		style.set_border_width_all(0)
		style.set_corner_radius_all(8)
		style.shadow_size = 0
		style.content_margin_top = 8
		style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	column.add_theme_constant_override("separation", 8 if use_vn else 4)
	body.custom_minimum_size.y = 65 if use_vn else 36
	speaker.add_theme_font_size_override("font_size", 20 if use_vn else 16)
	speaker.add_theme_color_override("font_color", Color("8a495a") if use_vn else Color("ded4c7"))
	body.add_theme_color_override("default_color", Color("473b3d") if use_vn else Color("fff8ed"))
	hint.add_theme_color_override("font_color", Color("89756b") if use_vn else Color("c8cbd0"))
	portrait.visible = use_vn
	presentation_transition = create_tween().set_parallel(true)
	presentation_transition.tween_property(tint, "modulate:a", 1.0 if use_vn else 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	portrait.modulate.a = 0.0
	if use_vn:
		presentation_transition.tween_property(portrait, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)

func _set_performer(role: int) -> void:
	if speaking_role == role:
		return
	speaking_role = role
	performance_changed.emit(role)

func close() -> void:
	if not active or transitioning:
		return
	transitioning = true
	speech_remaining = 0.0
	choice_pause_remaining = 0.0
	choice_pause_started = false
	_set_performer(DialogueEntry.Speaker.NONE)
	transition = create_tween()
	transition.tween_property(self, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	transition.tween_callback(dismiss_immediately)

func dismiss_immediately() -> void:
	if transition != null and transition.is_running():
		transition.kill()
	if presentation_transition != null and presentation_transition.is_running():
		presentation_transition.kill()
	if portrait_transition != null and portrait_transition.is_running():
		portrait_transition.kill()
	portrait.self_modulate.a = 1.0
	portrait_target = null
	var was_active := active
	speech_remaining = 0.0
	choice_pause_remaining = 0.0
	choice_pause_started = false
	_set_performer(DialogueEntry.Speaker.NONE)
	active = false
	transitioning = false
	conversation = null
	vn_presentation = false
	hide()
	if was_active:
		closed.emit()

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if conversation.allow_cancel:
				close()
			else:
				get_viewport().set_input_as_handled()
				return
		elif event.physical_keycode in [KEY_E, KEY_ENTER, KEY_SPACE]:
			advance()
		else:
			return
		get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()
