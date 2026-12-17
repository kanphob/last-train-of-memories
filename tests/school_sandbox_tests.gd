extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	checks += 1
	print(("TEST_PASS " if condition else "TEST_FAIL ") + label)
	if not condition:
		failures += 1

func _capture(id: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://test-results/sandbox_%s.png" % id) == OK, "capture_" + id)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.menu.modes.current_tab = 1
	main.menu.sandbox_requested.emit()
	var sandbox := main.sandbox as SchoolSandbox
	_check(sandbox != null and main.session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "debug_menu_launches_local_sandbox")
	if sandbox == null:
		quit(1)
		return
	_check(not sandbox.editing and not main.session.local_controls_blocked, "sandbox_starts_in_freewalk")
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	sandbox._input(tab)
	_check(not main.menu.visible and sandbox.panel.visible and sandbox.students.size() == 3, "three_named_preview_actors_and_tools")
	_check(sandbox.area_picker.item_count == 7 and sandbox.pose_picker.item_count > 0, "all_school_areas_and_pose_bank_available")
	var first := sandbox.students[0]
	var second := sandbox.students[1]
	var initial := first.global_position
	await create_timer(1.1).timeout
	_check(first.global_position.distance_to(initial) > 1.0 and first.is_on_floor() and first.actor.state == "walk", "npc_walks_using_its_body_and_ground")
	_check(not second.active_pose.is_empty() and second.actor.animator.current_animation.begins_with("sandbox_pose/"), "npc_holds_retargeted_pose_without_interrupting_walker")
	await _capture("courtyard")
	var player: TownPlayer = main.session.local_player()
	var click_floor := player.camera_rig.camera.unproject_position(Vector3(0.8, 0.0, 2.2))
	_check(sandbox.place_on_floor(click_floor) and first.global_position.distance_to(Vector3(0.8, 0.05, 2.2)) < 0.35, "free_placement_uses_walkable_ground")
	var pose: String = sandbox.pose_picker.get_item_metadata(0)
	sandbox.place_student(0, &"school_hallway", 0)
	_check(first.room_id == &"school_hallway" and sandbox.show_area(&"school_hallway"), "place_actor_and_visit_hallway")
	await create_timer(0.3).timeout
	_check(first.visible and not second.visible and main.session.local_player().room_id == &"school_hallway", "only_current_area_actors_are_visible")
	var visited := first.visits
	sandbox.follow_route(0, &"school_hallway", 0, pose)
	for tick in range(530):
		if first.visits > visited:
			break
		await physics_frame
	_check(first.visits > visited and first.active_pose == pose and first.is_on_floor(), "patrol_reaches_next_marker_and_poses")
	sandbox.area_picker.select(2)
	sandbox._refresh_stops()
	_check(sandbox.focus_student(0) and root.get_camera_3d() == sandbox.inspection_camera, "focus_camera_shows_the_selected_npc")
	await create_timer(0.28).timeout
	await _capture("hallway_pose")
	var paused_at := first.position
	await create_timer(2.65).timeout
	_check(first.position.distance_to(paused_at) > 0.6 and first.active_pose.is_empty(), "actor_resumes_route_after_pose")
	_check(sandbox.set_pose(0, pose) and first.route.is_empty(), "manual_pose_stops_route")
	sandbox._input(tab)
	_check(not sandbox.editing and not main.session.local_controls_blocked, "tab_switches_to_playable_exploration")
	sandbox._input(tab)
	_check(sandbox.editing and main.session.local_controls_blocked, "tab_restores_edit_controls")
	sandbox.exit_requested.emit()
	await process_frame
	_check(not is_instance_valid(sandbox) and not main.session.active and main.menu.visible, "return_disposes_sandbox_only")
	main.queue_free()
	print("SCHOOL_SANDBOX_TESTS_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
