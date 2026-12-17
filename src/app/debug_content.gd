class_name DebugContent
extends RefCounted
## Optional experimental casting. Never mutates the production definitions/story.
const STUDENT_PATH: String = "res://assets/characters/custom_student/nanako.tres"
const EXPRESSION_FOLDER: String = "res://assets/characters/custom_student/portraits/expressions_v1/"
const EXPRESSION_PATH: String = EXPRESSION_FOLDER + "%s.png"
# Scene 03 entry index -> [VN portrait, 3D facial cue].
const STORY_CUES: Dictionary[int, Array] = {
	0: ["annoyed", "aa_annoyed"], # Impact
	2: ["disappointed", "aa_sad"], # Documents
	4: ["suspicious", "aa_suspicious"], # Spoken question
	6: ["gentle_smile", "aa_gentle_smile"], # Help
	8: ["angry", "aa_angry"], # Confront
	10: ["thinking", "aa_curious"], # Late
	12: ["surprised", "aa_surprised"], # Concern
	13: ["scared", "aa_worried"], # Rush
}

static func student() -> CharacterDefinition:
	return load(STUDENT_PATH) as CharacterDefinition

static func add_showcase(world: Node3D) -> void:
	# Static art review, instantiated equally on each Debug peer. No NPC service,
	# dialogue ownership, replicated state or production-world casting changes.
	world.add_child(load("res://scenes/characters/mengmeng_showcase.tscn").instantiate())
	AddonTexturePalette.apply(world)

static func story(base: DialogueConversation) -> DialogueConversation:
	var result := base.duplicate(true) as DialogueConversation
	result.portrait = load(EXPRESSION_PATH % "neutral") as Texture2D
	result.location_name = "DEBUG • Scene 03 — การพบกันโดยบังเอิญ / 08:27 น."
	for index: int in STORY_CUES:
		var entry := result.entries[index]
		var cue := STORY_CUES[index]
		entry.portrait_expression = cue[0]
		entry.facial_expression = cue[1]
		result.portrait_expressions[entry.portrait_expression] = load(EXPRESSION_PATH % entry.portrait_expression) as Texture2D
	return result
