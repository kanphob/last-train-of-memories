class_name HairChainSimulator
extends RefCounted
## World-space Verlet particles, spring targets, length/cone constraints/colliders.
var rest: PackedVector3Array
var positions: PackedVector3Array
var previous: PackedVector3Array
var lengths: PackedFloat32Array
var stiffness: float = 90.0
var damping: float = 8.0
var gravity: float = 1.5
var max_angle: float = 0.65

func configure(points: PackedVector3Array, _kind: String) -> void:
	rest = points
	lengths.clear(); positions.clear(); previous.clear()
	for i in range(1, points.size()): lengths.append(points[i-1].distance_to(points[i]))

func reset(frame: Transform3D) -> void:
	positions.clear()
	for point: Vector3 in rest: positions.append(frame * point)
	previous = positions.duplicate()

func step(frame: Transform3D, colliders: Array[Dictionary], delta: float) -> void:
	if positions.size() != rest.size(): reset(frame)
	positions[0] = frame * rest[0]
	previous[0] = positions[0]
	for i in range(1, positions.size()):
		var position := positions[i]
		var velocity := (position-previous[i]) * exp(-damping*delta)
		var force := (frame*rest[i]-position)*stiffness + Vector3.DOWN*gravity
		positions[i] += velocity + force*delta*delta
		previous[i] = position
	for iteration in range(5):
		positions[0] = frame*rest[0]
		for i in range(1, positions.size()):
			var origin := positions[i-1]
			var rest_direction := (frame.basis*(rest[i]-rest[i-1])).normalized()
			var direction := (positions[i]-origin).normalized()
			if direction.is_zero_approx(): direction = rest_direction
			var angle := rest_direction.angle_to(direction)
			if angle > max_angle:
				direction = rest_direction.slerp(direction, max_angle/angle).normalized()
			positions[i] = origin + direction*lengths[i-1]*frame.basis.get_scale().x
			for collider: Dictionary in colliders:
				positions[i] = project_outside(positions[i], collider)

static func project_outside(point: Vector3, collider: Dictionary) -> Vector3:
	var local: Vector3 = collider["inverse"] * point - collider["center"]
	var radius: Vector3 = collider["radius"]
	var unit := local/radius
	if unit.length_squared() >= 1.0: return point
	if unit.is_zero_approx(): unit = Vector3.BACK
	return collider["frame"] * (collider["center"] + unit.normalized()*radius)
