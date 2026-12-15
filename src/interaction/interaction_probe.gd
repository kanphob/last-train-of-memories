class_name InteractionProbe
extends Node
## Discovers candidates locally. The session validates requests on the host.
const REACH: float = 3.0
var candidate: TownInteractable

func _physics_process(_delta: float) -> void:
	candidate = null
	var player := get_parent() as TownPlayer
	if player.camera_rig == null:
		return
	var camera := player.camera_rig.camera
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_basis.z * 12.0, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider is TownInteractable:
		var item := hit.collider as TownInteractable
		if player.global_position.distance_to(item.global_position) <= REACH:
			candidate = item
	# Talking should not require pixel-perfect aim. Prefer the ray target, then
	# find a nearby conversation target in front of the player's camera.
	if candidate != null:
		return
	var nearest: float = REACH
	for node: Node in get_tree().get_nodes_in_group("conversation_targets"):
		var item := node as TownInteractable
		if item == null or item.get_world_3d() != player.get_world_3d():
			continue
		var distance := player.global_position.distance_to(item.global_position)
		var toward := item.global_position - player.global_position
		toward.y = 0
		var forward := -camera.global_basis.z
		forward.y = 0
		if distance > nearest or forward.normalized().dot(toward.normalized()) < 0.35:
			continue
		var sight := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, item.global_position + Vector3.UP, 1)
		var obstruction := player.get_world_3d().direct_space_state.intersect_ray(sight)
		if obstruction.is_empty() or obstruction.collider == item:
			candidate = item
			nearest = distance
