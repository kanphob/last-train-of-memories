class_name CinematicCamera
extends Camera3D
## Local shot framing; no gameplay camera or authoritative transforms change.
var shot: StringName
var desired_position: Vector3
var desired_target: Vector3
var desired_fov: float = 44.0
var initialized: bool = false
@export_range(1.2, 4.0, 0.05) var dialogue_distance: float = 1.70
@export_range(24.0, 50.0, 0.5) var dialogue_fov: float = 30.0

func frame_dialogue(male: CharacterPresentation, female: CharacterPresentation, role: int, snap: bool = false) -> void:
	var parent := get_parent() as Node3D
	if role == DialogueEntry.Speaker.NONE:
		var middle := (male.global_position + female.global_position) * 0.5
		frame(&"dialogue_two_shot", parent.to_local(middle + Vector3(1.4, 1.9, 5.3)), parent.to_local(middle + Vector3(0.65, 0.65, 0)), 42, snap)
		return
	var actor := female if role == DialogueEntry.Speaker.NPC else male
	var listener := male if role == DialogueEntry.Speaker.NPC else female
	var toward := listener.global_position - actor.global_position
	toward.y = 0.0
	if toward.length_squared() < 0.001:
		toward = Vector3.BACK
	toward = toward.normalized()
	var right := Vector3.UP.cross(toward)
	var head := actor_head(actor)
	var from := head + toward * dialogue_distance + right * 0.65 + Vector3.UP * 0.06
	# Keep the speaking head above the textbox and left of the NPC portrait.
	var at := head - Vector3.UP * 0.08 + right * (0.30 if role == DialogueEntry.Speaker.NPC else 0.10)
	frame(&"dialogue_npc_close" if role == DialogueEntry.Speaker.NPC else &"dialogue_player_close", parent.to_local(from), parent.to_local(at), dialogue_fov, snap)

static func actor_head(actor: CharacterPresentation) -> Vector3:
	var bones: Dictionary = actor.model.get_meta("humanoid_bones", {})
	var skeletons := actor.model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var skeleton := skeletons[0] as Skeleton3D
		var index := skeleton.find_bone(bones.get("head", ""))
		if index >= 0:
			return skeleton.global_transform * skeleton.get_bone_global_pose(index).origin
	return actor.global_position + Vector3.UP * 1.55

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
