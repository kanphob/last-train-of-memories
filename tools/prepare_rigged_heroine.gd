extends "res://tools/prepare_named_students.gd"
## Compatibility command; prepares the named Nanako runtime.
func _run() -> void:
	_prepare(STUDENTS[0])
	quit()
