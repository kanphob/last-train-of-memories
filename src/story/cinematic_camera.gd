class_name CinematicCamera
extends Camera3D
## Local shot framing; no gameplay camera or authoritative transforms change.
var shot: StringName
var desired_position: Vector3
var desired_target: Vector3
var desired_fov: float = 44.0
var initialized: bool = false

func frame(id: StringName, from: Vector3, at: Vector3, lens: float = 44.0, snap: bool = false) -> void:
	shot = id
	desired_position = from
	desired_target = at
	desired_fov = lens
	if snap or not initialized:
		position = from
		look_at((get_parent() as Node3D).to_global(at))
		fov = lens
		initialized = true

func _process(delta: float) -> void:
	if not initialized:
		return
	var weight := 1.0 - exp(-5.0 * delta)
	position = position.lerp(desired_position, weight)
	var wanted := global_transform.looking_at((get_parent() as Node3D).to_global(desired_target))
	global_basis = global_basis.slerp(wanted.basis, weight).orthonormalized()
	fov = lerpf(fov, desired_fov, weight)
