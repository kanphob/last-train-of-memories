class_name CharacterStance
extends Node
## Physics stance only. Animation and camera consume the resulting stance.
const STANDING_HEIGHT: float = 1.8
# Covers the taller moving sneak pose as well as the lower idle crouch.
const CROUCH_HEIGHT: float = 1.45
var crouched: bool = false
@onready var body: CharacterBody3D = get_parent() as CharacterBody3D
@onready var collider: CollisionShape3D = body.get_node("Collision") as CollisionShape3D

func _ready() -> void:
	# PackedScene instances initially share this resource.
	collider.shape = collider.shape.duplicate()

func request(wanted: bool) -> void:
	if wanted and body.is_on_floor():
		apply(true)
	elif not wanted and crouched and can_stand():
		apply(false)

func can_stand() -> bool:
	if not crouched:
		return true
	var capsule := CapsuleShape3D.new()
	capsule.radius = (collider.shape as CapsuleShape3D).radius
	# Leave a small gap above the supporting floor to avoid false floor hits.
	capsule.height = STANDING_HEIGHT - 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = body.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, STANDING_HEIGHT * 0.5 + 0.01, 0))
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func apply(value: bool) -> void:
	if crouched == value:
		return
	crouched = value
	var height := CROUCH_HEIGHT if value else STANDING_HEIGHT
	(collider.shape as CapsuleShape3D).height = height
	collider.position.y = height * 0.5
