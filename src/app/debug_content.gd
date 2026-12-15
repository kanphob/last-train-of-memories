class_name DebugContent
extends RefCounted
## Optional experimental casting. Never mutates the production definitions/story.
const STUDENT_PATH: String = "res://assets/characters/custom_student/heroine_definition.tres"

static func student() -> CharacterDefinition:
	return load(STUDENT_PATH) as CharacterDefinition

static func story(base: DialogueConversation) -> DialogueConversation:
	var result := base.duplicate(true) as DialogueConversation
	var definition := student()
	result.portrait = definition.portrait_expressions["neutral"]
	result.portrait_expressions = definition.portrait_expressions.duplicate()
	result.location_name = "DEBUG • Scene 03 — การพบกันโดยบังเอิญ / 08:27 น."
	var poses: Dictionary[int, String] = {0: "curious", 2: "curious", 4: "curious", 6: "greeting", 8: "curious", 10: "mysterious", 12: "mysterious", 13: "mysterious"}
	for index: int in poses:
		result.entries[index].portrait_expression = poses[index]
	return result
