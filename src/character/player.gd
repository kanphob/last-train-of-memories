class_name TownPlayer
extends CharacterBody3D
## Server owns physics. Clients render interpolated authoritative transforms.
const WALK_SPEED: float = 4.0
const RUN_SPEED: float = 7.0
const JUMP_SPEED: float = 6.0
const GRAVITY: float = 18.0
const CROUCH_SPEED: float = 1.6
var peer_id: int = 1
var entity_id: String = ""
var motion_state: String = "idle"
var input_direction: Vector2 = Vector2.ZERO
var input_running: bool = false
var input_crouching: bool = false
var talking: bool = false
var in_conversation: bool = false
var story_locked: bool = false
var airborne_state: String = "jump"
var jump_pending: bool = false
var input_age: float = 0.0
var target_position: Vector3
var target_yaw: float = 0.0
var received_snapshot: bool = false
var camera_rig: ThirdPersonRig
var interaction: InteractionProbe
var interaction_remaining: float = 0.0
@onready var presentation: CharacterPresentation = $Visual
@onready var stance: CharacterStance = $Stance

func configure(id: int, spawn: Vector3) -> void:
	peer_id = id
	entity_id = "player:%d" % id
	position = spawn
	target_position = spawn
	var label := Label3D.new()
	label.text = "You" if id == multiplayer.get_unique_id() else "Player %d" % id
	label.position.y = 2.2
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.layers = ThirdPersonRig.NAMEPLATE_LAYER
	add_child(label)
	if id == multiplayer.get_unique_id():
		camera_rig = ThirdPersonRig.new()
		add_child(camera_rig)
		interaction = InteractionProbe.new()
		add_child(interaction)

func set_input(direction: Vector2, running: bool, jump: bool, crouching: bool = false) -> void:
	var locked := in_conversation or story_locked
	input_direction = Vector2.ZERO if locked else direction.limit_length(1.0)
	input_running = running and not locked
	input_crouching = crouching and not locked
	jump_pending = not locked and (jump_pending or jump)
	input_age = 0.0

func _physics_process(delta: float) -> void:
	interaction_remaining = maxf(0.0, interaction_remaining - delta)
	if camera_rig != null:
		camera_rig.target_height = 1.0 if stance.crouched else 1.5
	if not multiplayer.is_server():
		if received_snapshot:
			position = position.lerp(target_position, 1.0 - exp(-18.0 * delta))
			if not presentation.conversation_active:
				$Visual.rotation.y = lerp_angle($Visual.rotation.y, target_yaw, 1.0 - exp(-18.0 * delta))
		presentation.set_state(motion_state)
		return
	input_age += delta
	if input_age > 0.35:
		input_direction = Vector2.ZERO
		jump_pending = false
	stance.request(input_crouching)
	var speed: float = CROUCH_SPEED if stance.crouched else (RUN_SPEED if input_running else WALK_SPEED)
	velocity.x = input_direction.x * speed
	velocity.z = input_direction.y * speed
	if is_on_floor():
		airborne_state = "jump"
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump_pending and not stance.crouched and not in_conversation and not story_locked:
		velocity.y = JUMP_SPEED
		airborne_state = "jump_run" if input_running and input_direction.length_squared() > 0.01 else "jump"
	jump_pending = false
	move_and_slide()
	if input_direction.length_squared() > 0.01:
		$Visual.rotation.y = atan2(-velocity.x, -velocity.z)
	if not is_on_floor():
		motion_state = airborne_state
	elif in_conversation:
		motion_state = "talk" if talking else "idle"
	elif story_locked:
		motion_state = "idle"
	elif stance.crouched:
		motion_state = "crouch_walk" if input_direction.length_squared() > 0.01 else "crouch_idle"
	elif input_direction.length_squared() > 0.01:
		motion_state = "run" if input_running else "walk"
	elif interaction_remaining > 0.0:
		motion_state = "interaction"
	else:
		motion_state = "idle"
	presentation.set_state(motion_state)
	if position.y < -12.0:
		position = Vector3(0, 1, 0)
		velocity = Vector3.ZERO

func apply_snapshot(at: Vector3, yaw: float, state: String, crouching: bool = false) -> void:
	target_position = at
	target_yaw = yaw
	motion_state = state
	stance.apply(crouching)
	if not received_snapshot or position.distance_to(at) > 12.0:
		position = at
	received_snapshot = true

func begin_interaction() -> void:
	# Called only after host validation. Movement/jump may interrupt the gesture.
	interaction_remaining = 0.8

func set_story_locked(value: bool) -> void:
	story_locked = value
	if value:
		stance.request(false)
		set_input(Vector2.ZERO, false, false)

func set_conversation(target: Node3D, speaking: bool) -> void:
	# Host-approved membership is separate from the current speaking pose.
	in_conversation = target != null
	talking = speaking and in_conversation
	presentation.set_conversation_pose(target, talking)
	if in_conversation:
		if multiplayer.is_server():
			stance.request(false)
		set_input(Vector2.ZERO, false, false)
	else:
		interaction_remaining = 0.0
		presentation.set_state("idle")
