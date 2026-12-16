extends "res://tools/prepare_named_students.gd"
## Compatibility command; prepares the named Mengmeng runtime.
func _run() -> void:
	_prepare(STUDENTS[1])
	quit()
