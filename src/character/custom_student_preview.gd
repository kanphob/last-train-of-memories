extends Node3D
## Isolated art review. No game/session references or shared input-map changes.
@onready var character: CharacterPresentation = $Character
@onready var camera: Camera3D = $Camera
var yaw: float = 0.0
var distance: float = 3.1
var dialogue: DialogueView
var motion_review: bool = false
var review_age: float = 0.0
var review_origin: Vector3
var review_yaw: float = 0.0
const CONVERSATION: DialogueConversation = preload("res://assets/dialogue/custom_student_preview.tres")

func _ready() -> void:
	dialogue = DialogueView.new()
	$CanvasLayer.add_child(dialogue)
	dialogue.opened.connect(func() -> void: $CanvasLayer/Help.hide())
	dialogue.performance_changed.connect(func(role: int) -> void:
		character.set_conversation_pose(camera, role == DialogueEntry.Speaker.NPC)
	)
	dialogue.closed.connect(func() -> void:
		$CanvasLayer/Help.show()
		character.set_conversation_pose(null, false, true)
		character.set_state("idle")
	)

func _unhandled_input(event: InputEvent) -> void:
	if dialogue.active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_8:
			stop_motion_review()
		match event.physical_keycode:
			KEY_E:
				stop_motion_review()
				character.set_state("idle")
				dialogue.begin(CONVERSATION)
			KEY_P:
				if motion_review: stop_motion_review()
				else: start_motion_review()
			KEY_F:
				for spring: Node in character.model.find_children("SpringHair", "SkeletonModifier3D", true, false):
					spring.set_simulation_enabled(not spring.simulation_enabled)
			KEY_1: character.set_state("idle")
			KEY_2: character.set_state("walk")
			KEY_3: character.set_state("run")
			KEY_4: character.set_state("talk")
			KEY_5: character.play_action(&"kneel_down")
			KEY_6: character.play_action(&"pickup")
			KEY_7: character.set_state("crouch_idle")
			KEY_8: character.set_state("jump")
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x * 0.01
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.8, distance - 0.18)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(4.5, distance + 0.18)

func start_motion_review() -> void:
	if motion_review or dialogue.active: return
	review_origin = character.position; review_yaw = character.rotation.y
	review_age = 0.0; motion_review = true

func stop_motion_review() -> void:
	if not motion_review: return
	motion_review = false
	character.position = review_origin; character.rotation.y = review_yaw
	character.set_state("idle")
	for spring: Node in character.model.find_children("SpringHair", "SkeletonModifier3D", true, false):
		spring.reset_simulation()

func advance_motion_review(delta: float) -> void:
	if not motion_review:
		return
	review_age += delta
	var age := review_age
	var offset := Vector3.ZERO
	var turn := 0.0
	var pose := "idle"
	if age >= 1.0 and age < 3.0:
		offset.z = -(age-1.0); pose = "walk"
	elif age >= 3.0 and age < 5.0:
		offset.z = -2.0-3.0*(age-3.0); pose = "run"
	elif age >= 5.0 and age < 6.0:
		var t := age-5.0
		offset = Vector3(0, 3.2*t*(1.0-t), -8.0-3.0*t); pose = "jump"
	elif age >= 6.0 and age < 7.0:
		offset.z = -11.0; turn = PI*smoothstep(0.0, 1.0, age-6.0)
	elif age >= 7.0 and age < 9.0:
		offset.z = -11.0+2.5*(age-7.0); turn = PI; pose = "run"
	elif age >= 9.0:
		offset.z = -6.0; turn = PI
	if age >= 12.0:
		review_age = 0.0
		character.position = review_origin; character.rotation.y = review_yaw
		character.set_state("idle")
		for spring: Node in character.model.find_children("SpringHair", "SkeletonModifier3D", true, false):
			spring.reset_simulation()
	else:
		character.position = review_origin + offset
		character.rotation.y = review_yaw + turn
		character.set_state(pose)

func _process(delta: float) -> void:
	advance_motion_review(delta)
	var target := character.position + Vector3(0, lerpf(1.62, 1.0, clampf((distance - 0.8) / 2.0, 0.0, 1.0)), 0)
	camera.position = target + Vector3(sin(yaw), 0.06, -cos(yaw)) * distance
	camera.look_at(target)
