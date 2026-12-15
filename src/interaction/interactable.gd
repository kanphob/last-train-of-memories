class_name TownInteractable
extends StaticBody3D
@export var entity_id: String = "town_notice"
@export var conversation_id: StringName
@export var interaction_offset: Vector3 = Vector3.ZERO
@export var prompt: String = "Read welcome notice"
@export_multiline var message: String = "Welcome to the school town! This courtyard is our Phase 1 multiplayer test space."
var talking: bool = false
var in_conversation: bool = false

func set_conversation(target: Node3D, speaking: bool) -> void:
	in_conversation = target != null
	talking = speaking and in_conversation
	var presentation := get_node_or_null("Visual") as CharacterPresentation
	if presentation != null:
		presentation.set_conversation_pose(target, talking, true)
