class_name TownPlayer
extends CharacterBody3D
## Server owns physics. Clients render interpolated authoritative transforms.
signal door_aligned(door: SchoolDoor)
signal door_walking(door: SchoolDoor)
signal door_crossed(door: SchoolDoor)
signal door_aborted(door: SchoolDoor)

enum Passage { NONE, ALIGN, OPEN, CROSS, ARRIVE }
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
var room_id: StringName = &"courtyard"
var room_snapshot_floor := -1
var room_entry_position: Vector3
var passage: Passage = Passage.NONE
var passage_door: SchoolDoor
var phase_time := 0.0
var opening_with_grip := false
var door_grip: DoorGripIK
var arrival_forward: Vector3
var opening_school_door: bool:
	get:
		return passage == Passage.OPEN and opening_with_grip
var camera_rig: ThirdPersonRig
var interaction: InteractionProbe
var interaction_remaining: float = 0.0
@onready var presentation: CharacterPresentation = $Visual
@onready var stance: CharacterStance = $Stance

func configure(id: int, spawn: Vector3, uses_touch: bool = false) -> void:
	peer_id = id
	entity_id = "player:%d" % id
	position = spawn
	target_position = spawn
	room_entry_position = spawn
	var label := Label3D.new()
	label.text = "You" if id == multiplayer.get_unique_id() else "Player %d" % id
	label.position.y = 2.2
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.layers = ThirdPersonRig.NAMEPLATE_LAYER
	add_child(label)
	if id == multiplayer.get_unique_id():
		camera_rig = ThirdPersonRig.new()
		camera_rig.touch_look = uses_touch
		add_child(camera_rig)
		interaction = InteractionProbe.new()
		add_child(interaction)

func set_input(direction: Vector2, running: bool, jump: bool, crouching: bool = false) -> void:
	var locked := in_conversation or story_locked or passage != Passage.NONE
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
		if passage == Passage.ARRIVE:
			_arrival_walk(delta)
		if received_snapshot:
			position = position.lerp(target_position, 1.0 - exp(-18.0 * delta))
			if not presentation.conversation_active:
				$Visual.rotation.y = lerp_angle($Visual.rotation.y, target_yaw, 1.0 - exp(-18.0 * delta))
		if not opening_school_door:
			presentation.set_state(motion_state)
		return
	input_age += delta
	if input_age > 0.35:
		input_direction = Vector2.ZERO
		jump_pending = false
	stance.request(input_crouching)
	var speed: float = CROUCH_SPEED if stance.crouched else (RUN_SPEED if input_running else WALK_SPEED)
	var walk := input_direction * speed if passage == Passage.NONE else _passage_velocity(delta)
	velocity.x = walk.x
	velocity.z = walk.y
	if is_on_floor():
		airborne_state = "jump"
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif jump_pending and not stance.crouched and not in_conversation and not story_locked:
		velocity.y = JUMP_SPEED
		airborne_state = "jump_run" if input_running and input_direction.length_squared() > 0.01 else "jump"
	jump_pending = false
	move_and_slide()
	if walk.length_squared() > 0.01:
		var travel_yaw := atan2(-walk.x, -walk.y)
		$Visual.rotation.y = travel_yaw if passage == Passage.NONE else lerp_angle($Visual.rotation.y, travel_yaw, 1.0 - exp(-22.0 * delta))
	if not is_on_floor():
		motion_state = airborne_state
	elif in_conversation:
		motion_state = "talk" if talking else "idle"
	elif story_locked:
		motion_state = "idle"
	elif passage != Passage.NONE:
		motion_state = "walk" if walk.length_squared() > 0.01 else "idle"
	elif stance.crouched:
		motion_state = "crouch_walk" if input_direction.length_squared() > 0.01 else "crouch_idle"
	elif input_direction.length_squared() > 0.01:
		motion_state = "run" if input_running else "walk"
	elif interaction_remaining > 0.0:
		motion_state = "interaction"
	else:
		motion_state = "idle"
	if not opening_school_door:
		presentation.set_state(motion_state)
	if passage == Passage.CROSS and passage_door.depth(global_position) <= SchoolDoor.PORTAL_DEPTH:
		door_crossed.emit(passage_door)
	if position.y < -12.0:
		position = Vector3(0, 1, 0) if room_id == &"courtyard" else room_entry_position
		velocity = Vector3.ZERO

func arrive_in_room(room: StringName, at: Vector3, yaw: float, sequence: int) -> void:
	passage_door = null
	passage = Passage.ARRIVE
	phase_time = 0.0
	arrival_forward = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	room_id = room
	room_snapshot_floor = sequence
	room_entry_position = at
	position = at
	target_position = at
	target_yaw = yaw
	$Visual.rotation.y = yaw
	velocity = Vector3.ZERO
	jump_pending = false
	set_input(Vector2.ZERO, false, false, stance.crouched)
	motion_state = "walk"
	reset_physics_interpolation()

func align_to_door(door: SchoolDoor) -> void:
	passage_door = door
	passage = Passage.ALIGN
	phase_time = 0.0
	set_input(Vector2.ZERO, false, false)

func begin_school_door(door: SchoolDoor, with_grip: bool, animation_library: AnimationLibrary) -> void:
	passage_door = door
	passage = Passage.OPEN
	phase_time = 0.0
	opening_with_grip = with_grip
	target_yaw = door.rotation.y
	$Visual.rotation.y = target_yaw
	if not with_grip:
		return
	var animator := presentation.animator
	if animator != null:
		if not animator.has_animation_library(&"school_door"):
			animator.add_animation_library(&"school_door", animation_library)
		if not is_instance_valid(door_grip):
			var model := presentation.model
			var rigs := model.find_children("*", "Skeleton3D", true, false)
			if not rigs.is_empty():
				var modifier := DoorGripIK.new()
				if modifier.bind(rigs[0] as Skeleton3D, model.get_meta("humanoid_bones", {}), animator):
					door_grip = modifier
				else:
					modifier.free()
		if is_instance_valid(door_grip):
			door_grip.target = door.grip
		presentation.state = ""
		animator.play(&"school_door/Push", 0.15)

func begin_crossing_door(door: SchoolDoor) -> void:
	passage_door = door
	passage = Passage.CROSS
	phase_time = 0.0
	if is_instance_valid(door_grip):
		door_grip.target = null

func cancel_school_door() -> void:
	passage_door = null
	passage = Passage.NONE
	phase_time = 0.0
	if is_instance_valid(door_grip):
		door_grip.target = null

func _passage_velocity(delta: float) -> Vector2:
	if passage == Passage.ARRIVE:
		return _arrival_walk(delta)
	phase_time += delta
	if phase_time > 3.0:
		door_aborted.emit(passage_door)
		return Vector2.ZERO
	if passage == Passage.OPEN:
		var delay := SchoolDoor.GRIP_WALK_DELAY if opening_with_grip else SchoolDoor.SWING_DURATION
		if phase_time >= delay:
			door_walking.emit(passage_door)
		return Vector2.ZERO
	var goal := passage_door.grip_stand() if passage == Passage.ALIGN else passage_door.crossing_goal()
	var offset := Vector2(goal.x - position.x, goal.z - position.z)
	if passage == Passage.ALIGN and offset.length() < 0.045:
		door_aligned.emit(passage_door)
		return Vector2.ZERO
	return offset.limit_length(delta * 2.05) / delta

func _arrival_walk(delta: float) -> Vector2:
	phase_time += delta
	if phase_time > 0.30:
		cancel_school_door()
		return Vector2.ZERO
	return Vector2(arrival_forward.x, arrival_forward.z) * 1.75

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
