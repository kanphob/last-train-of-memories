class_name ItemDefinition
extends Resource
@export var item_id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export_range(1, 99) var max_stack: int = 1
@export var quest_item: bool = false
