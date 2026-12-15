extends "res://src/character/custom_student_preview.gd"
## Dedicated local art review using the game's live courtyard and morning light.
## Instantiates its own environment; never edits or replaces the game's actors.
func _ready() -> void:
	super._ready()
	for path: String in ["WorldEnvironment", "Sun", "Fill"]:
		get_node(path).free()
	var courtyard := load("res://scenes/world/school_courtyard.tscn").instantiate() as Node3D
	# The art review features the new identity alone; ordinary play keeps its NPC.
	courtyard.get_node("Classmate").free()
	add_child(courtyard)
	character.position = Vector3(0, 0.04, 4)
	yaw = PI
	character.rotation.y = PI
	$CanvasLayer/Help.text = "Custom Student 01 — ทดสอบ portrait ในลานโรงเรียน\nE คุย / Enter อ่านต่อ / Esc ปิด · เมาส์ขวาลากหมุน / ล้อเมาส์ซูม"
	dialogue.begin(CONVERSATION)
