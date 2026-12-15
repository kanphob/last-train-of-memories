extends SceneTree
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/portrait_pose_" + label + ".png") == OK, "capture_" + label)

func _run() -> void:
	var scene := load("res://scenes/characters/custom_student_dialogue.tscn").instantiate() as Node3D
	root.add_child(scene)
	var view: DialogueView = scene.dialogue
	var data := load("res://assets/dialogue/custom_student_preview.tres") as DialogueConversation
	var definition: CharacterDefinition = scene.character.definition
	for key: String in ["greeting", "curious", "mysterious"]:
		var texture: Texture2D = data.portrait_expressions[key]
		_check(texture == definition.portrait_expressions[key], key + "_belongs_to_custom_identity")
		var image := texture.get_image()
		_check(image.detect_alpha() == Image.ALPHA_BLEND and image.get_pixel(0, 0).a == 0.0, key + "_true_alpha")
		_check(texture.get_size() == Vector2(1024, 1536), key + "_consistent_canvas")
	view.begin(data)
	await create_timer(0.55).timeout
	_check(view.portrait.texture == data.portrait_expressions["greeting"], "greeting_selected_on_open")
	view.advance() # Reveal greeting.
	await _capture("greeting")
	view.advance() # Curious question.
	# Sample the actual tween deterministically; shader/frame hitches can exceed 0.2 s.
	view.portrait_transition.pause()
	view.portrait_transition.custom_step(0.04)
	_check(view.portrait.self_modulate.a > 0.0 and view.portrait.self_modulate.a < 0.99, "pose_change_fades_image")
	view.portrait_transition.play()
	await create_timer(0.23).timeout
	_check(view.portrait.texture == data.portrait_expressions["curious"] and view.portrait.self_modulate.a > 0.99, "curious_fade_completes")
	await _capture("curious")
	view.advance() # Reveal choices.
	await create_timer(0.23).timeout
	_check(not view.portrait.visible and view.choices.visible, "choices_hide_portrait")
	view.choose(2)
	await create_timer(0.23).timeout
	_check(not view.portrait.visible and not view.vn_presentation, "player_line_remains_plain")
	await _capture("player")
	view.advance()
	view.advance() # Mysterious answer.
	await create_timer(0.25).timeout
	_check(view.portrait.texture == data.portrait_expressions["mysterious"] and view.portrait.visible, "mysterious_selected_after_player")
	view.advance()
	await _capture("mysterious")
	view.dismiss_immediately()
	var fixture := data.duplicate() as DialogueConversation
	var entry := DialogueEntry.new()
	entry.text = "Fallback"
	entry.portrait_expression = "missing"
	fixture.entries = [entry]
	_check(fixture.portrait_for(entry) == fixture.portrait, "unknown_pose_uses_legacy_portrait")
	fixture.portrait_expressions["missing"] = null
	_check(fixture.portrait_for(entry) == fixture.portrait, "null_pose_uses_legacy_portrait")
	view.begin(fixture)
	await create_timer(0.5).timeout
	_check(view.portrait.texture == fixture.portrait and view.portrait.visible, "fallback_renders")
	entry.portrait_expression = "curious"
	view._show_line(0)
	await create_timer(0.04).timeout
	entry.portrait_expression = "mysterious"
	view._show_line(0)
	await create_timer(0.25).timeout
	_check(view.portrait.texture == data.portrait_expressions["mysterious"] and view.portrait.self_modulate.a > 0.99, "rapid_pose_change_keeps_latest")
	entry.portrait_expression = "greeting"
	view._show_line(0)
	view.dismiss_immediately()
	view.begin(data)
	await create_timer(0.5).timeout
	_check(view.portrait.texture == data.portrait_expressions["greeting"] and view.portrait.self_modulate.a > 0.99, "cancel_midfade_and_reopen_resets")
	view.dismiss_immediately()
	fixture.portrait = null
	entry.portrait_expression = "curious"
	view.begin(fixture)
	await create_timer(0.5).timeout
	_check(view.vn_presentation and view.portrait.texture == data.portrait_expressions["curious"], "expression_map_works_without_base_portrait")
	view.dismiss_immediately()
	scene.free()
	print("PORTRAIT_POSE_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
