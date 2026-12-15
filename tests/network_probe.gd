extends Node
## Opt-in integration harness. Never loaded during ordinary play.
var session: TownSession
var role: String
var elapsed: float = 0.0
var started: bool = false
var initial: Vector3
var moved: bool = false
var jumped: bool = false
var noticed: bool = false
var rejected: bool = false
var peak: int = 0
var checked: bool = false
var disconnect_seen: bool = false
var rejoined: bool = false
var first_id: int = 0
var finished: bool = false
var saw_run_animation: bool = false
var saw_jump_animation: bool = false
var saw_interaction_animation: bool = false
var dialogue_count: int = 0
var saw_authored_run: bool = false

func _ready() -> void:
	session = get_parent().session
	var args := OS.get_cmdline_user_args()
	role = args[args.find("--test-role") + 1]
	var port: int = int(args[args.find("--test-port") + 1])
	session.notice_received.connect(func(_text: String) -> void: noticed = true)
	session.left_world.connect(func() -> void: rejected = true)
	session.dialogue_requested.connect(func(_id: StringName) -> void: dialogue_count += 1)
	if role in ["host", "capacity_host", "render"]:
		_check(session.host_game(port) == OK, "host_start")
	else:
		_check(session.join_game("127.0.0.1", port) == OK, "join_start")
	# Run after regular input sampling so synthetic input takes precedence.
	process_physics_priority = 100

func _physics_process(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	peak = maxi(peak, session.players.size())
	if role == "render":
		if elapsed > 3.0:
			_check(get_viewport().get_texture().get_image().save_png("res://test-results/phase2-character.png") == OK, "render_capture")
			_finish()
		return
	if role == "capacity_host":
		if elapsed > 18.0:
			_check(peak == 10, "capacity_exactly_ten")
			_finish()
		return
	if role == "capacity_client":
		if elapsed > 12.0:
			_check(session.ready_for_input and peak == 10, "capacity_client_roster")
			_finish()
		return
	if role == "overflow":
		if elapsed > 11.0:
			_check(rejected and not session.ready_for_input, "eleventh_rejected")
			_finish()
		return
	if role == "host":
		if elapsed > 2.0 and not checked:
			checked = true
			var player := session.local_player()
			var before := player.input_direction
			session._accept_input(1, Vector2(NAN, 0), false, false)
			_check(player.input_direction == before, "nonfinite_input_rejected")
			session._accept_input(1, Vector2(1000, 1000), false, false)
			_check(player.input_direction.length() <= 1.001, "input_speed_clamped")
			session._accept_input(987654, Vector2.ONE, false, false)
			_check(not session.players.has(987654), "unknown_sender_rejected")
			noticed = false
			session._accept_interaction(1, "town_notice")
			_check(not noticed, "distant_interaction_rejected")
			player.position = Vector3(2, 0.01, 0)
			session.request_times.clear()
			session._accept_interaction(1, "town_notice")
			_check(noticed, "near_interaction_accepted")
			player.set_input(Vector2.RIGHT, false, false)
			player.input_age = 1.0
			player._physics_process(1.0 / 60.0)
			_check(player.input_direction == Vector2.ZERO, "stale_input_stopped")
			var rig := player.camera_rig
			var zoom := InputEventMouseButton.new()
			zoom.button_index = MOUSE_BUTTON_WHEEL_UP
			zoom.pressed = true
			for index in range(30):
				rig._unhandled_input(zoom)
			_check(is_equal_approx(rig.distance, 2.0), "camera_zoom_minimum")
			zoom.button_index = MOUSE_BUTTON_WHEEL_DOWN
			for index in range(30):
				rig._unhandled_input(zoom)
			_check(is_equal_approx(rig.distance, 10.0), "camera_zoom_maximum")
			rig.yaw = -0.5
			rig.pitch = -1.0
			rig.pivot.rotation.y = 0.0
			rig._process(1.0 / 60.0)
			_check(rig.pivot.rotation.y < 0.0 and rig.pivot.rotation.y > -0.5, "camera_rotation_smoothing")
		if peak >= 2 and session.players.size() == 1:
			disconnect_seen = true
		if elapsed > 12.0:
			_check(peak >= 2, "host_saw_client")
			_check(disconnect_seen, "disconnect_despawn")
			_check(dialogue_count == 0 and not get_parent().dialogue.active, "client_dialogue_does_not_open_on_host")
			_finish()
		return
	if session.ready_for_input:
		var player := session.local_player()
		saw_run_animation = saw_run_animation or player.presentation.state == "run"
		saw_authored_run = saw_authored_run or player.presentation.animator.current_animation == "authored/Running"
		saw_jump_animation = saw_jump_animation or player.presentation.state in ["jump", "jump_run"]
		saw_interaction_animation = saw_interaction_animation or player.presentation.state == "interaction"
		if not started:
			started = true
			initial = player.position
			first_id = multiplayer.get_unique_id()
		# Exercise real client RPCs and server-side jump/movement, not local transforms.
		if rejoined and elapsed >= 6.0 and elapsed < 6.4:
			session.submit_input(Vector2.LEFT, false, false)
		elif rejoined and elapsed < 5.3:
			session.submit_input(Vector2(1, -1).normalized(), false, false)
		elif elapsed < 2.5:
			session.submit_input(Vector2.RIGHT, true, elapsed > 0.7 and elapsed < 0.9)
		else:
			session.submit_input(Vector2.ZERO, false, false)
		moved = moved or player.position.distance_to(initial) > 2.0
		jumped = jumped or player.position.y > 0.8
		if elapsed > 3.5 and not checked:
			checked = true
			_check(session.players.size() == 2, "late_join_roster")
			_check(session.last_snapshot > 5, "snapshots_received")
			_check(moved, "client_authoritative_movement")
			_check(jumped, "client_jump")
			_check(saw_run_animation and saw_jump_animation, "replicated_locomotion_animations")
			_check(saw_authored_run, "replicated_authored_running_clip")
			session.leave_game("Test reconnect")
		if rejoined and elapsed > 5.3 and elapsed < 6.0:
			session.request_interaction("town_notice")
		if rejoined and elapsed > 6.5 and dialogue_count == 0:
			session.request_interaction("npc:main_f_01")
		if elapsed > 7.4 and rejoined:
			_check(session.players.size() == 2, "reconnect_roster")
			_check(multiplayer.get_unique_id() != first_id, "reconnect_fresh_identity")
			_check(noticed, "client_interaction_roundtrip")
			_check(saw_interaction_animation, "replicated_interaction_animation")
			_check(dialogue_count == 1 and get_parent().dialogue.active, "requester_local_dialogue_rpc")
			_check(session.local_controls_blocked, "dialogue_blocks_client_controls")
			_finish()
	elif checked and not rejoined and elapsed > 4.5:
		rejoined = true
		var args := OS.get_cmdline_user_args()
		session.join_game("127.0.0.1", int(args[args.find("--test-port") + 1]))
	if elapsed > 10.0:
		_check(false, "client_timeout")

func _check(condition: bool, label: String) -> void:
	if not condition:
		printerr("TEST_FAIL %s %s" % [role, label])
		finished = true
		get_tree().quit(1)
	else:
		print("TEST_PASS %s %s" % [role, label])

func _finish() -> void:
	if finished:
		return
	finished = true
	session.leave_game("Test finished")
	print("TEST_COMPLETE " + role)
	get_tree().quit()
