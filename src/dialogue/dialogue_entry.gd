class_name DialogueEntry
extends Resource
enum Speaker { NONE = -1, NPC = 0, PLAYER = 1 }
## Actor identity is explicit; display-name changes never change the performer.
@export var speaker_role: Speaker = Speaker.NPC
@export var speaker_name: String = ""
## Optional visual pose/expression key; unknown keys use the conversation portrait.
@export var portrait_expression: String = "neutral"
## Optional 3D acting cue when its vocabulary differs from the portrait keys.
@export var facial_expression: String = ""
@export_multiline var text: String = ""
@export var next_line: int = -1
@export var choices: Dictionary[String, int] = {}
## Optional stable story command identifiers; ordinary dialogue leaves this empty.
@export var choice_ids: Dictionary[String, StringName] = {}
@export var event_id: StringName
