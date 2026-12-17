class_name SandboxStudent
extends CharacterBody3D
## A local preview actor with the existing humanoid rig and static level collision.
const SPEED := 1.65
var display_name: String
var room_id: StringName
var actor: CharacterPresentation
var route := PackedVector3Array()
var next_stop := 0
var visits := 0
var waiting := 0.0
var blocked_age := 0.0
var blocked := false
var route_pose := ""
var active_pose := ""
var poses := AnimationLibrary.new()

func configure(label: String, definition: CharacterDefinition) -> void:
	display_name = label
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.25
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.70
	body.shape = capsule
	body.position.y = 0.85
	add_child(body)
	actor = (preload("res://scenes/characters/humanoid.tscn").instantiate() as CharacterPresentation)
	actor.definition = definition
	add_child(actor)
	if actor.animator != null:
		actor.animator.add_animation_library(&"sandbox_pose", poses)
	var caption := Label3D.new()
	caption.position = Vector3(0, 1.93, 0)
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.font = SchoolRoom.THAI_FONT
	caption.font_size = 42
	caption.pixel_size = 0.0025
	caption.outline_size = 5
	caption.text = label
	add_child(caption)

func place(room: StringName, at: Vector3) -> void:
	stop()
	room_id = room
	global_position = at + Vector3.UP * 0.05
	velocity = Vector3.ZERO
	reset_physics_interpolation()

func patrol(points: PackedVector3Array, first_stop: int, pose_at_stop: String) -> void:
	stop()
	route = points
	next_stop = first_stop
	route_pose = pose_at_stop

func stop() -> void:
	route = PackedVector3Array()
	waiting = 0.0
	blocked_age = 0.0
	blocked = false
	_play_locomotion("idle")

func pose(pose_id: String) -> bool:
	stop()
	return _show_pose(pose_id)

func _physics_process(delta: float) -> void:
	var drive := Vector2.ZERO
	if waiting > 0.0:
		waiting = maxf(0.0, waiting - delta)
	elif not route.is_empty():
		drive = _route_movement()
	velocity.x = drive.x
	velocity.z = drive.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - TownPlayer.GRAVITY * delta
	move_and_slide()
	if drive.length_squared() > 0.01:
		var yaw := atan2(-drive.x, -drive.y)
		actor.rotation.y = lerp_angle(actor.rotation.y, yaw, 1.0 - exp(-12.0 * delta))
		_play_locomotion("walk")
		var moved := get_position_delta()
		blocked_age = 0.0 if Vector2(moved.x, moved.z).length_squared() > 0.00005 else blocked_age + delta
		if blocked_age > 1.25:
			stop()
			blocked = true

func _route_movement() -> Vector2:
	var offset := route[next_stop] - global_position
	var drive := Vector2(offset.x, offset.z)
	if drive.length() > 0.13:
		return drive.normalized() * SPEED
	visits += 1
	next_stop = (next_stop + 1) % route.size()
	waiting = 1.85 if _show_pose(route_pose) else 0.55
	if active_pose.is_empty():
		_play_locomotion("idle")
	return Vector2.ZERO

func _show_pose(id: String) -> bool:
	if id.is_empty() or actor.animator == null:
		return false
	var key := StringName("Pose_" + id)
	if not poses.has_animation(key):
		var animation := VamPoseBank.preview(id, actor.model)
		if animation == null:
			return false
		animation.loop_mode = Animation.LOOP_LINEAR
		poses.add_animation(key, animation)
	actor.animator.play(StringName("sandbox_pose/" + String(key)), 0.24)
	active_pose = id
	return true

func _play_locomotion(state: String) -> void:
	if not active_pose.is_empty():
		actor.state = ""
		active_pose = ""
	actor.set_state(state)
