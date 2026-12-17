class_name OpeningCutscene
extends Node
## UI/session adapter; the local Scene03Sequence owns choreography and camera shots.
signal started
signal finished
enum Mode { OFF, INTRO, WAIT, DIALOGUE, DEPARTURE, REWARD }
const STAGE: PackedScene = preload("res://scenes/story/scene03_stage.tscn")
const CONVERSATION: DialogueConversation = preload("res://assets/dialogue/scene03_accident.tres")
var active: bool = false
var mode: Mode = Mode.OFF
var age: float = 0.0
var session: TownSession
var dialogue: DialogueView
var stage: Scene03Sequence
var male: CharacterPresentation
var female: CharacterPresentation
var camera: Camera3D
var previous_camera: Camera3D
var held_books: Node3D
var pearl: Node3D
var scattered: Array[Node3D] = []
var tweens: Array[Tween] = []
var hidden_actors: Dictionary[Node3D, bool] = {}
var impacted: bool = false
var detached: bool = false
var dialogue_complete: bool = false
var drop_start: Vector3
var drop_end: Vector3
var ui: Control
var flash: ColorRect
var subtitle: Label
var reward: PanelContainer
var cancel: Button
var title: Label
var pickup_started: bool = false
var active_conversation: DialogueConversation
var preview_only := false

func setup(source: TownSession, view: DialogueView) -> void:
	session = source
	dialogue = view
	ui.theme = view.theme
	session.opening.phase_received.connect(_on_phase)
	session.left_world.connect(_cleanup)
	view.performance_changed.connect(_perform)
	view.facial_cue.connect(func(role: int, expression: String) -> void:
		if active and mode == Mode.DIALOGUE:
			stage.set_dialogue_expression(role, expression)
	)
	view.shot_requested.connect(func(role: int) -> void:
		if active and mode == Mode.DIALOGUE:
			stage.dialogue_speaker = role
	)
	view.choice_selected.connect(_choose)
	view.event_reached.connect(func(id: StringName) -> void:
		if active and mode == Mode.DIALOGUE and id == &"gather_books":
			_gather_books()
	)
	view.completed.connect(func(id: StringName) -> void:
		if active and id == CONVERSATION.conversation_id:
			dialogue_complete = true
	)
	view.closed.connect(func() -> void:
		if active and mode == Mode.DIALOGUE:
			if preview_only:
				_cleanup()
				return
			mode = Mode.WAIT
			session.opening.command(OpeningAuthority.Command.DIALOGUE_DONE if dialogue_complete else OpeningAuthority.Command.CANCEL)
	)

func _ready() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 40
	add_child(canvas)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui)
	title = Label.new()
	title.position = Vector2(30, 20)
	title.text = "Scene 03 — การพบกันโดยบังเอิญ\n08:27 น."
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(title)
	cancel = Button.new()
	cancel.text = "ออกจากฉาก  [Esc]"
	cancel.anchor_left = 1.0
	cancel.anchor_right = 1.0
	cancel.offset_left = -220
	cancel.offset_right = -24
	cancel.offset_top = 24
	cancel.offset_bottom = 62
	cancel.pressed.connect(_cancel)
	ui.add_child(cancel)
	subtitle = Label.new()
	subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	subtitle.offset_top = -110
	subtitle.offset_bottom = -36
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 28)
	subtitle.add_theme_color_override("font_shadow_color", Color.BLACK)
	subtitle.add_theme_constant_override("shadow_offset_x", 2)
	subtitle.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(subtitle)
	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(flash)
	reward = PanelContainer.new()
	reward.anchor_left = 0.24
	reward.anchor_right = 0.76
	reward.anchor_top = 0.15
	reward.anchor_bottom = 0.88
	reward.add_theme_stylebox_override("panel", _card_style())
	ui.add_child(reward)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	reward.add_child(column)
	var icon := TextureRect.new()
	icon.texture = InventoryService.PEARL.icon
	icon.custom_minimum_size = Vector2(180, 180)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(icon)
	var text := Label.new()
	text.text = "ได้รับไอเทมเนื้อเรื่อง\n" + InventoryService.PEARL.display_name + "\n\n" + InventoryService.PEARL.description
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", Color("473b3d"))
	text.add_theme_font_size_override("font_size", 21)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(text)
	var button := Button.new()
	button.text = "เก็บไว้คืนเธอ — กลับเข้าเกม  [I เปิดกระเป๋า]"
	button.pressed.connect(_cleanup)
	column.add_child(button)
	ui.hide()

func _card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fcf1df")
	style.set_corner_radius_all(20)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	return style

func _on_phase(_run_id: int, phase: int) -> void:
	match phase:
		OpeningAuthority.Phase.INTRO:
			_begin()
		OpeningAuthority.Phase.DIALOGUE:
			if not active:
				return
			mode = Mode.DIALOGUE
			title.hide()
			stage.play_dialogue()
			subtitle.text = ""
			dialogue.begin(active_conversation)
			var reveal_world := create_tween()
			tweens.append(reveal_world)
			reveal_world.tween_property(flash, "color:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
		OpeningAuthority.Phase.DEPARTURE:
			if active:
				mode = Mode.DEPARTURE
				title.show()
				stage.play_departure()
		OpeningAuthority.Phase.COMPLETE:
			if active:
				mode = Mode.REWARD
				reward.show()
				subtitle.text = ""
				cancel.text = "กลับเข้าเกม  [Esc]"
		_:
			_cleanup()

func preview_dialogue() -> void:
	if active or not session.ready_for_input:
		return
	preview_only = true
	_begin()
	_on_phase(0, OpeningAuthority.Phase.DIALOGUE)

func _begin() -> void:
	if active:
		return
	active = true
	mode = Mode.INTRO
	dialogue_complete = false
	previous_camera = get_viewport().get_camera_3d()
	stage = STAGE.instantiate() as Scene03Sequence
	active_conversation = DebugContent.story(CONVERSATION) if session.debug_mode or preview_only else CONVERSATION
	if preview_only:
		active_conversation.allow_cancel = true
	if session.debug_mode or preview_only:
		(stage.get_node("Female") as CharacterPresentation).definition = DebugContent.student()
	session.world.add_child(stage)
	male = stage.male
	female = stage.female
	camera = stage.camera
	held_books = stage.held_books
	pearl = stage.pearl
	scattered = stage.scattered
	stage.player_name = dialogue.player_display_name
	stage.subtitle_changed.connect(func(text: String) -> void: subtitle.text = text)
	stage.intro_finished.connect(func() -> void:
		if active:
			mode = Mode.WAIT
			session.opening.command(OpeningAuthority.Command.INTRO_DONE)
	)
	stage.departure_finished.connect(func() -> void:
		if active:
			mode = Mode.WAIT
			session.opening.command(OpeningAuthority.Command.PICKUP)
	)
	camera.make_current()
	for actor: Node3D in [session.local_player().presentation, session.world.get_node("Classmate/Visual")]:
		hidden_actors[actor] = actor.visible
		actor.hide()
	ui.show()
	title.show()
	reward.hide()
	flash.color.a = 0.0
	cancel.text = "ออกจากฉาก  [Esc]"
	if preview_only:
		stage.male.position = stage.mark("MaleRecover")
		stage.female.position = stage.mark("FemaleRecover")
		stage.held_books.hide()
	else:
		stage.play_intro()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	started.emit()

func _process(_delta: float) -> void:
	if not active or not is_instance_valid(stage):
		return
	age = stage.age
	impacted = stage.impacted
	detached = stage.detached
	pickup_started = stage.pickup_started
	drop_start = stage.drop_start
	drop_end = stage.drop_end
	if mode == Mode.INTRO:
		flash.color.a = stage.flash_alpha

func _gather_books() -> void:
	stage.gathering_requested = true

func _perform(role: int) -> void:
	if active and mode == Mode.DIALOGUE:
		stage.speak(role)

func _choose(id: StringName) -> void:
	if active and mode == Mode.DIALOGUE and not preview_only:
		session.opening.command(OpeningAuthority.Command.CHOOSE, id)

func _cancel() -> void:
	if mode == Mode.REWARD or preview_only:
		_cleanup()
	elif active:
		session.opening.command(OpeningAuthority.Command.CANCEL)

func _input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		_cancel()
		get_viewport().set_input_as_handled()

func _cleanup() -> void:
	if not active:
		return
	active = false
	preview_only = false
	mode = Mode.OFF
	if dialogue.active and dialogue.conversation == active_conversation:
		dialogue.dismiss_immediately()
	for tween: Tween in tweens:
		if tween.is_valid():
			tween.kill()
	tweens.clear()
	for actor: Node3D in hidden_actors:
		if is_instance_valid(actor):
			actor.visible = hidden_actors[actor]
	hidden_actors.clear()
	if is_instance_valid(previous_camera) and previous_camera.is_inside_tree():
		previous_camera.make_current()
	if is_instance_valid(stage):
		stage.set_process(false)
		stage.queue_free()
	stage = null
	scattered.clear()
	ui.hide()
	finished.emit()
