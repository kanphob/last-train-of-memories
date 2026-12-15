extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _value(face: CharacterFace, channel: String) -> float:
	for binding: Dictionary in face.bindings:
		if binding["channel"] == channel:
			return (binding["mesh"] as MeshInstance3D).get_blend_shape_value(binding["index"])
	return -1.0

func _settle(face: CharacterFace, talking: bool, conversation: bool) -> void:
	for tick in range(60): face.update(1.0/60.0, talking, conversation)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(scene)
	scene.set_process(false)
	scene.get_node("CanvasLayer").hide()
	var actor: CharacterPresentation = scene.character
	actor.set_state("idle")
	actor.animator.advance(.3)
	actor.animator.pause()
	actor.set_process(false)
	var spring := actor.model.find_child("SpringHair", true, false) as StudentSpringHair
	spring.set_simulation_enabled(false)
	var face := actor.face
	_check(is_equal_approx(face.rest_smile, .5), "custom_definition_supplies_friendly_resting_smile")
	_check((load("res://assets/characters/male_student.tres") as CharacterDefinition).rest_smile == 0.0, "male_resting_expression_keeps_default")
	face.rest_smile = 0.0
	_settle(face, false, false)
	_check(_value(face, "smile") < .001 and _value(face, "mouth") < .001, "neutral_reference_has_closed_mouth")
	var head := CinematicCamera.actor_head(actor)+Vector3.UP*.04
	var camera: Camera3D = scene.camera
	camera.position = head+Vector3(0, .015, -.72)
	camera.look_at(head)
	camera.fov = 28
	var neutral: Image
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		neutral = root.get_texture().get_image()
		_check(neutral.save_png("res://test-results/smile_neutral_reference.png") == OK, "capture_neutral_reference")
	face.rest_smile = actor.definition.rest_smile
	_settle(face, false, false)
	_check(_value(face, "smile") > .45 and _value(face, "mouth") < .001, "resting_smile_lifts_corners_without_opening_mouth")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var friendly := root.get_texture().get_image()
		var difference := 0.0
		for y in range(120, 650, 2):
			for x in range(340, 940, 2):
				var a := neutral.get_pixel(x, y)
				var b := friendly.get_pixel(x, y)
				difference += absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
		print("RESTING_SMILE_RENDER_CHANGE=", difference)
		_check(difference > 2.0, "smile_changes_actual_face_render")
		_check(friendly.save_png("res://test-results/smile_friendly_rest.png") == OK, "capture_friendly_rest")
	face.expression = "greeting"
	_settle(face, true, true)
	_check(_value(face, "smile") > .65 and _value(face, "mouth") > .01, "greeting_smiles_more_while_speaking")
	face.expression = "concern"
	_settle(face, false, true)
	_check(_value(face, "smile") < .075 and _value(face, "concern") > .4 and _value(face, "mouth") < .001, "concern_softens_smile_and_stops_mouth")
	face.expression = "curious"
	_settle(face, true, true)
	_check(_value(face, "smile") > .45 and _value(face, "curious") > .4, "curiosity_keeps_a_gentle_friendly_expression")
	scene.free()
	print("SMILE_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
