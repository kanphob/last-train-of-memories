class_name Scene03Sequence
extends Node3D
## Local choreography only. Thirty seconds before VN and thirty after it.
signal intro_finished
signal departure_finished
signal subtitle_changed(text: String)
enum Mode { WAIT, INTRO, DIALOGUE, DEPARTURE }
const PACING: Scene03Pacing = preload("res://assets/story/scene03_pacing.tres")
const BOOKS: PackedScene = preload("res://scenes/story/book_stack.tscn")
const PEARL: PackedScene = preload("res://scenes/story/phoenix_pearl.tscn")
const DIALOGUE_POSES: Dictionary[String, String] = {
	"aa_annoyed": "19b", "aa_sad": "18", "aa_suspicious": "01b", "aa_gentle_smile": "01",
	"aa_angry": "19", "aa_curious": "06", "aa_surprised": "06b", "aa_worried": "18b",
}
var mode: Mode = Mode.WAIT
var age: float = 0.0
var beat: StringName
var cues: Dictionary[StringName, bool] = {}
var flash_alpha: float = 0.0
var impacted: bool = false
var detached: bool = false
var pickup_started: bool = false
var gathering_requested: bool = false
var drop_start: Vector3
var drop_end: Vector3
var held_books: Node3D
var pearl: Node3D
var scattered: Array[Node3D] = []
var scattered_origins: Array[Vector3] = []
var player_name: String = "คุณ"
var dialogue_speaker: int = DialogueEntry.Speaker.NONE
var heroine_pose: VamPoseLayer
## Authored courtyard tile top: 0.018 m center + 0.0175 m half-height.
@export var drop_surface_height: float = 0.0355
var last_tick: int = 0
@onready var male: CharacterPresentation = $Male
@onready var female: CharacterPresentation = $Female
@onready var camera: CinematicCamera = $Camera

func _ready() -> void:
	# Staged animation and route clocks share bounded time. A background-tab or
	# shader stall cannot finish a fall/get-up clip while choreography is paused.
	for actor: CharacterPresentation in [male, female]:
		actor.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if not female.face.imported_keys.is_empty():
		var skeleton := female.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		heroine_pose = VamPoseLayer.new()
		heroine_pose.mapping = female.model.get_meta("humanoid_bones")
		skeleton.add_child(heroine_pose)
	held_books = BOOKS.instantiate() as Node3D
	_attach(female, held_books, "leftHand", Vector3(0, 0.02, 0))
	pearl = PEARL.instantiate() as Node3D
	# The bead belongs to the drop/pickup staging, never the heroine's outfit.
	add_child(pearl)
	pearl.hide()

func mark(id: String) -> Vector3:
	return (get_node("Paths/" + id) as Node3D).position

func play_intro() -> void:
	mode = Mode.INTRO
	age = 0.0
	last_tick = Time.get_ticks_msec()
	cues.clear()
	male.position = mark("MaleStart")
	female.position = mark("FemaleStart")
	_action(male, &"look_around")
	_action(female, &"carry_books")
	camera.frame(&"establish", Vector3(7, 3.8, 21), Vector3(-0.5, 1.0, 10), 54, true)
	subtitle_changed.emit("08:27 — อีกไม่กี่นาทีก็จะเข้าเรียนแล้ว…")

func play_dialogue() -> void:
	mode = Mode.DIALOGUE
	age = 0.0
	last_tick = Time.get_ticks_msec()
	female.face.staged_expression = ""
	_state(male, "idle")
	_state(female, "idle")
	speak(DialogueEntry.Speaker.NONE)
	dialogue_speaker = DialogueEntry.Speaker.NONE
	_dialogue_shot(true)

func play_departure() -> void:
	mode = Mode.DEPARTURE
	age = 0.0
	last_tick = Time.get_ticks_msec()
	cues.clear()
	if heroine_pose != null:
		heroine_pose.select_pose("")
		female.face.staged_expression = "aa_worried"
	male.set_conversation_pose(null, false)
	female.set_conversation_pose(null, false)
	_state(male, "idle")
	_action(female, &"kneel_down")
	_action(male, &"acknowledge")
	held_books.hide()
	for book: Node3D in scattered:
		scattered_origins.append(book.position)
	subtitle_changed.emit("เธอรีบรวบหนังสือ… และหลบสายตาคุณอีกครั้ง")

func speak(role: int) -> void:
	male.animator.speed_scale = 1.0
	female.animator.speed_scale = 1.0
	male.set_conversation_pose(female, role == DialogueEntry.Speaker.PLAYER)
	female.set_conversation_pose(male, role == DialogueEntry.Speaker.NPC)

func set_dialogue_expression(role: int, expression: String) -> void:
	male.face.expression = expression if role == DialogueEntry.Speaker.PLAYER else "neutral"
	female.face.expression = expression if role == DialogueEntry.Speaker.NPC else "neutral"
	if heroine_pose != null:
		heroine_pose.select_pose(DIALOGUE_POSES.get(female.face.expression, ""))

func _process(_delta: float) -> void:
	# Shader/model upload and background browser tabs must not skip route beats.
	# Authority still enforces the unchanged real-time minimum for each phase.
	var now := Time.get_ticks_msec()
	var step := clampf((now - last_tick) / 1000.0, 0.0, 0.1)
	last_tick = now
	age += step
	match mode:
		Mode.INTRO:
			_intro(step)
		Mode.DIALOGUE:
			_dialogue_shot()
		Mode.DEPARTURE:
			_departure(step)
	for actor: CharacterPresentation in [male, female]:
		actor.animator.advance(step)

func _intro(delta: float) -> void:
	if age < PACING.male_run_start:
		beat = &"establish"
	elif age < PACING.impact_time:
		_once(&"male_run", PACING.male_run_start, func() -> void: _state(male, "run"))
		_once(&"female_run", PACING.female_run_start, func() -> void: _state(female, "run"))
		beat = &"crossing_paths"
		var near := 6.3
		var male_at := mark("MaleStart").lerp(mark("MaleNear"), _part(age, PACING.male_run_start, near)) if age < near else mark("MaleNear").lerp(mark("MaleContact"), _part(age, near, PACING.impact_time))
		_move(male, male_at, delta)
		male.animator.speed_scale = 1.0 if age < near else 0.6
		if age >= PACING.female_run_start:
			_move(female, female_route(age), delta)
			female.animator.speed_scale = 0.9 if age < PACING.female_clear_time else 0.6
		var t := _part(age, PACING.male_run_start, PACING.impact_time)
		camera.frame(&"crossing_paths", Vector3(3.6, 2.3, 20).lerp(Vector3(2.4, 2.1, 9.2), t), male.position.lerp(female.position, t * 0.45) + Vector3.UP, 48)
	elif age < PACING.recovery_time:
		_once(&"impact", PACING.impact_time, func() -> void:
			impacted = true
			if heroine_pose != null:
				female.face.staged_expression = "aa_hurt"
			_action(male, &"fall_forward")
			_action(female, &"fall_seated")
			_scatter()
			subtitle_changed.emit("หนังสือและเอกสารหลุดจากมือ กระจายไปทั่วพื้น")
		)
		beat = &"contact"
		male.position = mark("MaleContact").lerp(mark("MaleRecover"), smoothstep(0, 1, _part(age, PACING.impact_time, PACING.male_landing_time)))
		female.position = mark("FemaleContact").lerp(mark("FemaleRecover"), smoothstep(0, 1, _part(age, PACING.impact_time, PACING.female_landing_time)))
		_update_scatter(age - PACING.impact_time)
		_pair_shot(&"contact", 46, 5.6, .6)
	elif age < PACING.reactions_time:
		_once(&"get_up", PACING.recovery_time, func() -> void:
			_action(male, &"get_up")
			subtitle_changed.emit("คุณยันพื้น ค่อย ๆ ลุกขึ้น… เธอยังมองคุณอย่างไม่วางใจ")
		)
		_once(&"female_rise", PACING.female_rise_time, func() -> void: _action(female, &"seated_get_up"))
		beat = &"recovery"
		_pair_shot(&"recovery", 44, 5.7, lerpf(.6, 1.0, _part(age, PACING.recovery_time, PACING.reactions_time)))
	elif age < PACING.apology_time:
		_once(&"reactions", PACING.reactions_time, func() -> void:
			if heroine_pose != null:
				female.face.staged_expression = "aa_suspicious"
			_action(male, &"rub_shoulder")
			_action(female, &"look_behind")
		)
		beat = &"reactions"
		_face_pair(delta)
		_pair_shot(&"reactions", 43, 5.5)
	elif age < PACING.papers_time:
		_once(&"apology", PACING.apology_time, func() -> void:
			_action(male, &"acknowledge")
			_action(female, &"shake_head")
			subtitle_changed.emit("เธอชะงัก… ราวกับจำบางอย่างเกี่ยวกับคุณได้")
		)
		_once(&"apology_idle", 24.7, func() -> void: _idle_pair())
		beat = &"apology"
		_face_pair(delta)
		_pair_shot(&"apology", 41, 5.5)
	elif age < 27.0:
		_once(&"papers", PACING.papers_time, func() -> void: _action(male, &"look_around"))
		beat = &"papers"
		var middle := (male.position + female.position) * 0.5
		camera.frame(&"papers", middle + Vector3(3.0, 2.8, 6), middle + Vector3(0, 0.6, 0), 46)
	else:
		_once(&"eye_contact", 27.0, func() -> void:
			_idle_pair()
			subtitle_changed.emit("")
		)
		beat = &"eye_contact"
		_face_pair(delta)
		_pair_shot(&"eye_contact", 42, 5.0)
	if age >= PACING.flash_time:
		flash_alpha = _part(age, PACING.flash_time, PACING.flash_time + 0.3)
	if age >= PACING.intro_duration + 0.05:
		mode = Mode.WAIT
		intro_finished.emit()

func female_route(time: float) -> Vector3:
	if time < PACING.female_run_start:
		return mark("FemaleStart")
	if time < PACING.female_corner_time:
		return mark("FemaleStart").lerp(mark("FemaleCorner"), _part(time, PACING.female_run_start, PACING.female_corner_time))
	if time < PACING.female_clear_time:
		return mark("FemaleCorner").lerp(mark("FemaleClear"), _part(time, PACING.female_corner_time, PACING.female_clear_time))
	return mark("FemaleClear").lerp(mark("FemaleContact"), _part(time, PACING.female_clear_time, PACING.impact_time))

func _departure(delta: float) -> void:
	if age < PACING.gather_end:
		beat = &"gather_books"
		_once(&"stand_with_books", 3.3, func() -> void: _action(female, &"kneel_down", -1.0, true))
		_once(&"reader_wait", 2.1, func() -> void: _state(male, "idle"))
		var collect := _part(age, 2.2, 3.5)
		for index in range(scattered.size()):
			scattered[index].global_position = to_global(scattered_origins[index]).lerp(held_books.global_position, smoothstep(0, 1, collect))
			if collect >= 1:
				scattered[index].hide()
		if collect >= 1:
			held_books.show()
		_pair_shot(&"gather_books", 46, 6.0)
	elif age < PACING.leave_time:
		_once(&"farewell", PACING.gather_end, func() -> void:
			_action(female, &"dismiss")
			subtitle_changed.emit("???: ฉันต้องไปก่อน!")
		)
		beat = &"farewell"
		_pair_shot(&"farewell", 42, 5.5)
	elif age < PACING.walk_start:
		_once(&"leave", PACING.leave_time, func() -> void: _state(female, "run", 0.85))
		beat = &"hurried_exit"
		var exit_at := mark("FemaleRecover").lerp(mark("FemaleExitTurn"), _part(age, PACING.leave_time, PACING.drop_time)) if age < PACING.drop_time else mark("FemaleExitTurn").lerp(mark("SchoolEntry"), _part(age, PACING.drop_time, PACING.vanish_time))
		_move(female, exit_at, delta)
		_once(&"drop", PACING.drop_time, _drop_pearl)
		_once(&"call", PACING.call_time, func() -> void:
			_action(male, &"reach_out")
			subtitle_changed.emit(player_name + ": นี่เธอ !!! ..")
		)
		if age >= PACING.vanish_time:
			female.hide()
		if age < PACING.call_time:
			camera.frame(&"hurried_exit", Vector3(6, 3.3, 11), male.position.lerp(female.position, 0.5) + Vector3.UP, 52)
		elif age < 13.5:
			camera.frame(&"unanswered_call", male.position + Vector3(2.8, 1.8, 4), male.position + Vector3(0.4, 1.1, -1), 44)
		else:
			subtitle_changed.emit("เธอไม่ได้ยิน… และหายลับเข้าไปในอาคารเรียน")
			camera.frame(&"pearl_insert", drop_end + Vector3(0.8, 0.65, 1.5), drop_end, 38)
	elif age < PACING.pickup_start:
		_once(&"approach_pearl", PACING.walk_start, func() -> void: _state(male, "walk", 0.65))
		beat = &"approach_pearl"
		var stand_at := Vector3(drop_end.x, 0.0, drop_end.z + 0.6)
		_move(male, mark("MaleRecover").lerp(stand_at, _part(age, PACING.walk_start, PACING.walk_end)), delta)
		if age >= PACING.walk_end:
			_state(male, "idle")
		camera.frame(&"approach_pearl", drop_end + Vector3(2.4, 1.65, 3.2), male.position + Vector3(0, 0.8, -0.2), 44)
	elif age < PACING.pickup_end:
		_once(&"pickup", PACING.pickup_start, func() -> void:
			pickup_started = true
			_action(male, &"pickup")
		)
		beat = &"pickup"
		camera.frame(&"pickup", drop_end + Vector3(1.8, 1.2, 2.3), male.position + Vector3(0, 0.7, -0.25), 43)
		if age >= PACING.pickup_contact and not cues.has(&"pearl_in_hand"):
			pearl.global_position = to_global(drop_end).lerp(_hand_position(), _part(age, PACING.pickup_contact, PACING.pickup_contact + 0.35))
		_once(&"pearl_in_hand", PACING.pickup_contact + 0.35, func() -> void: _attach(male, pearl, "rightHand", Vector3(0, 0.04, 0)))
	elif age < PACING.inspect_end:
		_once(&"inspect", PACING.pickup_end, func() -> void:
			_action(male, &"carry_books")
			subtitle_changed.emit("ไข่มุกแก้วสีแดงเพลิง… ข้างในมีรอยสลักรูปนกฟีนิกซ์")
		)
		beat = &"inspect_pearl"
		camera.frame(&"inspect_pearl", male.position + Vector3(1.8, 1.75, 3), male.position + Vector3(0.3, 1.2, 0), 36)
	else:
		_once(&"keep_safe", PACING.inspect_end, func() -> void:
			pearl.hide()
			_action(male, &"acknowledge")
			subtitle_changed.emit("คุณเก็บมันไว้คืนเธอ… แต่มันยังอุ่นอยู่ในมือ")
		)
		beat = &"keep_safe"
	if detached and not cues.has(&"pearl_in_hand") and age < PACING.pickup_contact:
		var t := _part(age, PACING.drop_time, PACING.drop_time + 1.0)
		pearl.position = drop_start.lerp(drop_end, t * t)
		if t >= 1:
			pearl.position.y += absf(sin((age - PACING.drop_time - 1.0) * 10)) * 0.06 * exp(-3 * (age - PACING.drop_time - 1.0))
	if age >= PACING.departure_duration + 0.05:
		mode = Mode.WAIT
		departure_finished.emit()

func _drop_pearl() -> void:
	detached = true
	if pearl.get_parent() != self:
		pearl.reparent(self, true)
	drop_start = female.position + Vector3(0.15, 1.15, 0.12)
	var bead_radius := (pearl.get_node("Glass").mesh as SphereMesh).radius
	drop_end = Vector3(drop_start.x + 0.25, drop_surface_height + bead_radius + 0.001, drop_start.z + 0.3)
	pearl.position = drop_start
	pearl.show()

func _scatter() -> void:
	held_books.hide()
	for index in range(5):
		var book := BOOKS.instantiate() as Node3D
		add_child(book)
		if index > 1:
			for part: String in ["TealBook", "Pages", "RedBook", "RedPages"]:
				book.get_node(part).hide()
		book.global_position = held_books.global_position
		book.rotation.y = index * 1.7
		scattered.append(book)

func _update_scatter(time: float) -> void:
	for index in range(scattered.size()):
		var end := Vector3(-0.8 + index * 0.5, 0.06 if index < 2 else -0.07, 4.4 + sin(index * 1.8) * 0.7)
		var t := clampf(time / (0.9 + index * 0.12), 0, 1)
		scattered[index].position = female.position.lerp(end, t) + Vector3.UP * (1.0 - t + sin(t * PI) * 0.6)

func _dialogue_shot(snap: bool = false) -> void:
	camera.frame_dialogue(male, female, dialogue_speaker, snap)

func _pair_shot(id: StringName, lens: float, distance: float, target_height: float = 1.0) -> void:
	var middle := (male.position + female.position) * 0.5
	camera.frame(id, middle + Vector3(1.8, 2.0, distance), middle + Vector3(0, target_height, 0), lens)

func _face_pair(delta: float) -> void:
	_face(male, female.position - male.position, delta)
	_face(female, male.position - female.position, delta)

func _move(actor: CharacterPresentation, at: Vector3, delta: float) -> void:
	_face(actor, at - actor.position, delta)
	actor.position = at

func _face(actor: CharacterPresentation, direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() > 0.00001:
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))

func _idle_pair() -> void:
	_state(male, "idle")
	_state(female, "idle")

func _state(actor: CharacterPresentation, state: String, speed: float = 1.0) -> void:
	actor.set_state(state)
	actor.animator.speed_scale = speed

func _action(actor: CharacterPresentation, action: StringName, speed: float = 1, reverse: bool = false) -> void:
	actor.animator.speed_scale = 1.0
	if not actor.play_action(action, speed, reverse):
		actor.set_state("idle")

func _once(id: StringName, at: float, callback: Callable) -> void:
	if age >= at and not cues.has(id):
		cues[id] = true
		callback.call()

func _part(time: float, start: float, end: float) -> float:
	return clampf((time - start) / maxf(0.001, end - start), 0, 1)

func _attach(actor: CharacterPresentation, prop: Node3D, human: String, offset: Vector3) -> void:
	var skeleton := actor.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var anchor := BoneAttachment3D.new()
	anchor.bone_name = actor.model.get_meta("humanoid_bones")[human]
	skeleton.add_child(anchor)
	if prop.get_parent() == null:
		anchor.add_child(prop)
	else:
		prop.reparent(anchor, false)
	prop.position = offset

func _hand_position() -> Vector3:
	var skeleton := male.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bone := skeleton.find_bone(male.model.get_meta("humanoid_bones")["rightHand"])
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
