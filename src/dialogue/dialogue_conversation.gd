class_name DialogueConversation
extends Resource
@export var conversation_id: StringName
@export var speaker_name: String = "Classmate"
@export var location_name: String = "SCHOOL COURTYARD"
@export var background: Texture2D
## Live gameplay renders directly behind the overlay. False enables a static BG.
@export var live_background: bool = true
@export var portrait: Texture2D
## Local art only. Existing conversations keep their single portrait fallback.
@export var portrait_expressions: Dictionary[String, Texture2D] = {}

@export var allow_cancel: bool = true
## Keep the live two-shot clear in events that emphasize interacting 3D actors.
@export var compact_portrait: bool = false
## Optional question hold + camera-settle pause. Zero keeps ordinary choices immediate.
@export_range(0.0, 3.0, 0.05) var choice_pause_seconds: float = 0.0
@export var entries: Array[DialogueEntry] = []

func portrait_for(entry: DialogueEntry) -> Texture2D:
	var selected: Texture2D = portrait_expressions.get(entry.portrait_expression)
	return selected if selected != null else portrait
