extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok:
		failures += 1

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/student_dialogue_" + label + ".png") == OK, "capture_" + label)

func _run() -> void:
	var scene := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(scene)
	var view: DialogueView = scene.dialogue
	var actor: CharacterPresentation = scene.character
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	scene._unhandled_input(key)
	await create_timer(0.5).timeout
	_check(view.active and view.vn_presentation and view.portrait.visible, "preview_e_opens_new_character_vn")
	_check(view.portrait.texture == actor.definition.portrait_expressions["greeting"], "portrait_is_bound_to_new_identity_only")
	_check(view.portrait.texture.get_image().detect_alpha() == Image.ALPHA_BLEND, "generated_sprite_has_true_alpha")
	_check(actor.conversation_speaking and actor.animator.current_animation == "authored/TalkFemale", "preview_npc_speaks_during_npc_line")
	await _capture("npc")
	view.advance()
	view.advance()
	view.advance()
	await create_timer(0.22).timeout
	_check(view.choices.visible and not view.vn_presentation and not view.portrait.visible, "choices_remove_vn_portrait")
	_check(not actor.conversation_speaking, "choice_wait_uses_idle")
	view.choose(2)
	await create_timer(0.22).timeout
	_check(view.active and not view.vn_presentation and not view.portrait.visible and not actor.conversation_speaking, "player_reply_is_text_with_idle_npc")
	_check(view.tint.modulate.a < 0.01 and not view.location.visible, "plain_text_leaves_world_undimmed")
	var viewport_bottom := root.get_visible_rect().end.y
	_check(view.next_button.get_global_rect().end.y <= viewport_bottom and view.panel.get_global_rect().end.y <= viewport_bottom, "plain_text_controls_fit_viewport")
	await _capture("player")
	view.advance()
	view.advance()
	await create_timer(0.22).timeout
	_check(view.vn_presentation and view.portrait.visible and view.portrait.modulate.a > 0.99, "npc_return_fades_portrait_back")
	view.advance()
	view.advance()
	await create_timer(0.22).timeout
	_check(view.line_index == 4 and not view.vn_presentation and not view.portrait.visible and view.speaker.text.is_empty(), "narration_is_normal_gameplay_text")
	await _capture("narration")
	view.dismiss_immediately()
	_check(not actor.conversation_active and actor.state == "idle", "preview_close_restores_idle")
	var data := DialogueConversation.new()
	var entry := DialogueEntry.new()
	entry.speaker_role = DialogueEntry.Speaker.PLAYER
	entry.text = "Player first"
	data.entries.append(entry)
	data.live_background = false
	data.background = actor.definition.portrait_expressions["neutral"]
	data.portrait = data.background
	view.begin(data)
	await create_timer(0.5).timeout
	_check(not view.vn_presentation and not view.portrait.visible and not view.background.visible, "player_first_line_hides_static_vn_background")
	view.dismiss_immediately()
	entry.speaker_role = DialogueEntry.Speaker.NPC
	data.portrait = null
	view.begin(data)
	await create_timer(0.5).timeout
	_check(not view.vn_presentation and not view.portrait.visible, "missing_portrait_uses_text_fallback")
	view.dismiss_immediately()
	scene.free()
	print("DIALOGUE_PRESENTATION_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
