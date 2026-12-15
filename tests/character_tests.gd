extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("TEST_FAIL " + label)
	else:
		print("TEST_PASS " + label)

func _run() -> void:
	var view := preload("res://scenes/characters/humanoid.tscn").instantiate() as CharacterPresentation
	view.definition = CharacterDefinition.new()
	root.add_child(view)
	_check(view.is_fallback and view.missing_states.is_empty(), "fallback_complete")
	for key: String in CharacterPresentation.STATES:
		view.set_state(key)
		view.animator.advance(0.2)
		_check(view.animator.current_animation == key, "fallback_" + key)
	var definition := preload("res://assets/characters/default_student.tres").duplicate(true) as CharacterDefinition
	definition.gameplay_model = load("res://tests/fixtures/animated_skin.glb") as PackedScene
	view.definition = definition
	view.rebuild()
	_check(not view.is_fallback and view.missing_states.is_empty(), "glb_animation_mapping")
	_check(view.model.find_children("*", "Skeleton3D", true, false).size() == 1, "glb_skeleton_import")
	for key: String in CharacterPresentation.STATES:
		view.set_state(key)
		view.animator.advance(0.2)
		_check(view.animator.current_animation == definition.animation_names[key], "glb_" + key)
		_check(view.animator.get_animation(definition.animation_names[key]).loop_mode == (Animation.LOOP_LINEAR if key in CharacterPresentation.LOOPING_STATES else Animation.LOOP_NONE), "loop_" + key)
	var meshes := view.model.find_children("*", "MeshInstance3D", true, false)
	var replacements: int = 0
	for item: Node in meshes:
		var mesh := item as MeshInstance3D
		for index in range(mesh.mesh.get_surface_count()):
			if mesh.get_surface_override_material(index) is ShaderMaterial:
				replacements += 1
	_check(replacements == 3, "skin_hair_clothing_binding")
	view.set_state("invalid")
	_check(view.state == "idle", "invalid_state_fallback")
	definition.animation_names["jump"] = "MissingClip"
	definition.model_scale = 1.2
	definition.model_offset = Vector3(0, 0.1, 0)
	view.rebuild()
	view.set_state("jump")
	view.animator.advance(0.2)
	_check(view.missing_states == ["jump"] and view.animator.current_animation == "Idle", "missing_clip_idle_fallback")
	_check(view.model.scale.is_equal_approx(Vector3.ONE * 1.2) and view.model.position.is_equal_approx(definition.model_offset), "model_normalization")
	view.free()
	print("CHARACTER_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
