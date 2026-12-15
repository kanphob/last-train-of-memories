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
		_check(root.get_texture().get_image().save_png("res://test-results/camera_" + label + ".png") == OK, "capture_" + label)

func _safe(camera: Camera3D, actor: CharacterPresentation) -> bool:
	var point := camera.unproject_position(CinematicCamera.actor_head(actor)) / Vector2(root.size)
	return point.x > 0.08 and point.x < 0.70 and point.y > 0.06 and point.y < 0.65

func _span(camera: Camera3D, actor: CharacterPresentation) -> float:
	var head := CinematicCamera.actor_head(actor)
	return camera.unproject_position(head).distance_to(camera.unproject_position(head + Vector3.UP * 0.2))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(main)
	main._launch_game(true, false)
	var session: TownSession = main.session
	var view: DialogueView = main.dialogue
	var player := session.local_player()
	var npc := session.world.get_node("Classmate/Visual") as CharacterPresentation
	player.position = npc.get_parent().position + Vector3(0, 0.06, 2.2)
	await create_timer(0.3).timeout
	var gameplay_camera := player.camera_rig.camera
	session.request_interaction("npc:main_f_01")
	await create_timer(0.7).timeout
	var focus: DialogueCamera = main.dialogue_camera
	_check(focus.active and root.get_camera_3d() == focus.camera and focus.previous == gameplay_camera, "e_uses_requester_local_focus_camera")
	_check(focus.camera.shot == &"dialogue_npc_close" and focus.camera.fov < 38 and _safe(focus.camera, npc), "e_npc_close_shot_keeps_face_clear")
	await _capture("e_npc")
	view.advance()
	_check(focus.role == DialogueEntry.Speaker.NPC and not npc.conversation_speaking, "reading_keeps_speaker_focus_after_talking_stops")
	view._show_line(1)
	view.advance()
	await create_timer(0.7).timeout
	_check(focus.camera.shot == &"dialogue_two_shot" and focus.camera.fov > 40, "e_choices_return_to_wide_pair")
	view.choose(2)
	await create_timer(0.7).timeout
	_check(focus.camera.shot == &"dialogue_player_close" and _safe(focus.camera, player.presentation), "e_player_reply_focuses_male")
	await _capture("e_player")
	view.dismiss_immediately()
	_check(not focus.active and root.get_camera_3d() == gameplay_camera, "e_close_restores_original_camera")
	session.opening.request_start()
	var cutscene: OpeningCutscene = main.opening_cutscene
	var stage := cutscene.stage
	stage.male.position = stage.mark("MaleRecover")
	stage.female.position = stage.mark("FemaleRecover")
	stage.play_dialogue()
	cutscene.mode = OpeningCutscene.Mode.DIALOGUE
	view.begin(cutscene.active_conversation)
	await create_timer(0.8).timeout
	_check(not focus.active and root.get_camera_3d() == stage.camera, "story_retains_its_own_camera")
	_check(stage.camera.shot == &"dialogue_npc_close" and _safe(stage.camera, stage.female), "story_focuses_new_heroine_face")
	var close_span := _span(stage.camera, stage.female)
	await _capture("story_npc")
	var before := stage.camera.global_position
	view._show_line(1)
	_check(stage.camera.global_position.is_equal_approx(before), "speaker_switch_does_not_snap_camera")
	await create_timer(0.08).timeout
	_check(stage.camera.global_position.distance_to(before) > 0.01 and stage.camera.position.distance_to(stage.camera.desired_position) > 0.1, "speaker_switch_moves_through_intermediate_positions")
	await create_timer(0.9).timeout
	_check(stage.camera.shot == &"dialogue_player_close" and _safe(stage.camera, stage.male), "story_player_reply_focuses_protagonist")
	await _capture("story_player")
	view._show_line(4)
	view.advance()
	await create_timer(0.9).timeout
	_check(stage.camera.shot == &"dialogue_two_shot" and stage.camera.fov > 40, "story_choices_restore_wide_shot")
	_check(close_span > _span(stage.camera, stage.female) * 1.5, "speaker_face_is_measurably_larger_than_wide_shot")
	_check(_safe(stage.camera, stage.male) and _safe(stage.camera, stage.female), "wide_shot_keeps_both_heads_visible")
	await _capture("story_choices")
	view._show_line(3)
	_check(stage.dialogue_speaker == DialogueEntry.Speaker.NONE, "narration_requests_wide_framing")
	view.dismiss_immediately()
	await process_frame
	_check(not cutscene.active and root.get_camera_3d() == gameplay_camera, "story_cancel_restores_gameplay_camera")
	session.leave_game()
	main.free()
	print("DIALOGUE_CAMERA_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
