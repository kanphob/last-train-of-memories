class_name TownSession
extends Node
## Sole transport boundary. All RPC nodes retain server authority (peer 1).
signal status_changed(text: String)
signal entered_world
signal left_world
signal notice_received(text: String)
signal dialogue_requested(conversation_id: StringName)
const MAX_PLAYERS: int = 10
const DEFAULT_PORT: int = 24567
const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const WORLD_SCENE: PackedScene = preload("res://scenes/world/school_courtyard.tscn")
var players: Dictionary[int, TownPlayer] = {}
var world: Node3D
var school: SchoolCampus
var touch_controls: TouchPlayControls
var active: bool = false
## Host-selected world presentation, sent before late-join world creation.
var debug_mode: bool = false
var ready_for_input: bool = false
var status: String = "Offline"
var snapshot_clock: float = 0.0
var snapshot_sequence: int = 0
var last_snapshot: int = -1
var connect_age: float = 0.0
var request_times: Dictionary[int, int] = {}
var local_controls_blocked: bool = false
var local_crouch_requested: bool = false
## Host-approved participation and cosmetic speaker cues; no story progress.
var conversations: Dictionary[int, String] = {}
var conversation_speakers: Dictionary[int, int] = {}
var local_speaker_role: int = DialogueEntry.Speaker.NONE
var inventory: InventoryService
var opening: OpeningAuthority

func _ready() -> void:
	inventory = InventoryService.new()
	inventory.name = "Inventory"
	add_child(inventory)
	opening = OpeningAuthority.new()
	opening.name = "OpeningStory"
	add_child(opening)
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)

func host_game(port: int = DEFAULT_PORT) -> Error:
	if OS.has_feature("web"):
		return start_solo()
	if active:
		return ERR_ALREADY_IN_USE
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_PLAYERS - 1)
	if error != OK:
		_set_status("Host failed: %s" % error_string(error))
		return error
	multiplayer.multiplayer_peer = peer
	active = true
	ready_for_input = true
	_create_world(SchoolRoom.local_pack_available())
	_spawn_player(1, _spawn_point(1))
	_set_status("Hosting on UDP %d" % port)
	entered_world.emit()
	return OK

func start_solo() -> Error:
	if active:
		return ERR_ALREADY_IN_USE
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = true
	ready_for_input = true
	_create_world(SchoolRoom.local_pack_available())
	_spawn_player(1, _spawn_point(1))
	_set_status("Solo — local simulation")
	entered_world.emit()
	return OK

func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	if OS.has_feature("web"):
		_set_status("Online multiplayer requires the Windows version (ENet/UDP).")
		return ERR_UNAVAILABLE
	if active:
		return ERR_ALREADY_IN_USE
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address.strip_edges(), port)
	if error != OK:
		_set_status("Join failed: %s" % error_string(error))
		return error
	multiplayer.multiplayer_peer = peer
	active = true
	connect_age = 0.0
	_set_status("Connecting to %s:%d..." % [address, port])
	return OK

func leave_game(reason: String = "Disconnected") -> void:
	local_controls_blocked = false
	local_crouch_requested = false
	if uses_touch():
		touch_controls.set_active(false, false)
	active = false
	ready_for_input = false
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	request_times.clear()
	conversations.clear()
	conversation_speakers.clear()
	local_speaker_role = DialogueEntry.Speaker.NONE
	inventory.clear()
	opening.clear()
	if is_instance_valid(world):
		remove_child(world)
		world.queue_free()
	world = null
	school = null
	last_snapshot = -1
	snapshot_sequence = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_status(reason)
	left_world.emit()

func _create_world(with_school: bool) -> void:
	world = WORLD_SCENE.instantiate() as Node3D
	world.name = "World"
	if debug_mode:
		var visual := world.get_node("Classmate/Visual") as CharacterPresentation
		visual.definition = DebugContent.student()
		DebugContent.add_showcase(world)
	add_child(world)
	if with_school:
		school = SchoolCampus.new()
		school.name = "SchoolCampus"
		world.add_child(school)
		school.configure(world)
		school.crossed.connect(_cross_school_door)

func _spawn_point(slot: int) -> Vector3:
	return Vector3(float(slot % 5) * 1.6 - 3.2, 0.1, float(slot / 5) * 1.8 + 2.0)

@rpc("authority", "call_remote", "reliable", 0)
func _spawn_player(id: int, at: Vector3, room: StringName = SchoolCampus.COURTYARD) -> void:
	if players.has(id) or not is_instance_valid(world):
		return
	var player := PLAYER_SCENE.instantiate() as TownPlayer
	player.name = "Player_%d" % id
	world.add_child(player)
	player.configure(id, at, uses_touch())
	player.room_id = room
	if school != null and player.camera_rig != null:
		player.camera_rig.arm.collision_mask |= SchoolDoor.CAMERA_LAYER
	if multiplayer.is_server() and school != null:
		player.door_aligned.connect(_door_aligned.bind(player))
		player.door_walking.connect(_door_walking.bind(player))
		player.door_crossed.connect(_finish_school_crossing.bind(player))
		player.door_aborted.connect(_abort_school_crossing.bind(player))
	players[id] = player
	if multiplayer.is_server():
		inventory.ensure_player(id)

@rpc("authority", "call_remote", "reliable", 0)
func _despawn_player(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)

func _peer_connected(id: int) -> void:
	if not multiplayer.is_server():
		return
	if players.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	# A reliable ordered handshake builds the world and roster before enabling input.
	_initial_world.rpc_id(id, debug_mode, school != null)
	for existing_id: int in players:
		var existing := players[existing_id]
		_spawn_player.rpc_id(id, existing_id, existing.position, existing.room_id)
	var at := _spawn_point(players.size() + 1)
	_spawn_player(id, at)
	_spawn_player.rpc(id, at, SchoolCampus.COURTYARD)
	for reader: int in conversations:
		_conversation_state.rpc_id(id, reader, conversations[reader], conversation_speakers[reader])
	_world_ready.rpc_id(id)

@rpc("authority", "call_remote", "reliable", 0)
func _initial_world(host_debug_mode: bool = false, with_school: bool = false) -> void:
	if world == null:
		debug_mode = host_debug_mode
		_create_world(with_school)

@rpc("authority", "call_remote", "reliable", 0)
func _world_ready() -> void:
	ready_for_input = true
	_set_status("Connected to host")
	entered_world.emit()

func _peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		_finish_conversation(id)
		_despawn_player(id)
		_despawn_player.rpc(id)
		request_times.erase(id)
		opening.forget_player(id)
		inventory.forget_player(id)

func _connected() -> void:
	_set_status("Connected; receiving world...")

func _connection_failed() -> void:
	leave_game("Connection failed (unreachable host or session full)")

func _server_disconnected() -> void:
	leave_game("Host disconnected. You can join again from the menu.")

func _set_status(text: String) -> void:
	status = text
	status_changed.emit(text)

func _physics_process(delta: float) -> void:
	if not active:
		return
	if not ready_for_input:
		connect_age += delta
		if connect_age > 10.0:
			leave_game("Connection timed out (check IP, UDP port, and capacity)")
		return
	var local := local_player()
	if local != null and local.camera_rig != null:
		_submit_local_controls(local)
	if multiplayer.is_server():
		snapshot_clock += delta
		if snapshot_clock >= 0.05:
			snapshot_clock = 0.0
			snapshot_sequence += 1
			var rows: Array = []
			for id: int in players:
				var player: TownPlayer = players[id]
				rows.append([id, player.position, player.get_node("Visual").rotation.y, player.motion_state, player.stance.crouched, player.room_id])
			_receive_snapshot.rpc(snapshot_sequence, rows)

func _submit_local_controls(player: TownPlayer) -> void:
	if local_controls_blocked:
		submit_input(Vector2.ZERO, false, false)
		return
	var touch := uses_touch() and touch_controls.playing
	var keyboard_movement := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or touch
	var crouch_tap := touch and touch_controls.consume_tap(&"crouch")
	var jump_tap := touch and touch_controls.consume_tap(&"jump")
	var interact_tap := touch and touch_controls.consume_tap(&"interact")
	if crouch_tap or (keyboard_movement and Input.is_action_just_pressed("crouch")):
		local_crouch_requested = not local_crouch_requested
	var direction := player.camera_rig.movement_direction(touch_controls.stick if touch else Vector2.ZERO)
	var run := Input.is_action_pressed("run") or (touch and touch_controls.is_held(&"run"))
	var jump := jump_tap or (keyboard_movement and Input.is_action_just_pressed("jump"))
	submit_input(direction, run, jump, local_crouch_requested)
	if (interact_tap or Input.is_action_just_pressed("interact")) and player.interaction.candidate != null:
		request_interaction(player.interaction.candidate.entity_id)

func uses_touch() -> bool:
	return is_instance_valid(touch_controls) and touch_controls.enabled

func local_player() -> TownPlayer:
	return players.get(multiplayer.get_unique_id()) as TownPlayer

func submit_input(direction: Vector2, running: bool, jump: bool, crouching: bool = false) -> void:
	if not ready_for_input:
		return
	if multiplayer.is_server():
		_accept_input(1, direction, running, jump, crouching)
	else:
		_input_request.rpc_id(1, direction, running, jump, crouching)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _input_request(direction: Vector2, running: bool, jump: bool, crouching: bool) -> void:
	if multiplayer.is_server():
		_accept_input(multiplayer.get_remote_sender_id(), direction, running, jump, crouching)

func _accept_input(sender: int, direction: Vector2, running: bool, jump: bool, crouching: bool = false) -> void:
	if not players.has(sender) or not direction.is_finite():
		return
	players[sender].set_input(direction.limit_length(1.0), running, jump, crouching)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _receive_snapshot(sequence: int, rows: Array) -> void:
	if sequence <= last_snapshot:
		return
	last_snapshot = sequence
	for row: Array in rows:
		var id: int = row[0]
		if players.has(id) and players[id].room_id == row[5] and sequence > players[id].room_snapshot_floor:
			players[id].apply_snapshot(row[1], row[2], row[3], row[4])

func _cross_school_door(player: TownPlayer, door: SchoolDoor) -> void:
	if not multiplayer.is_server() or players.get(player.peer_id) != player or player.room_id != door.room_id:
		return
	if player.story_locked or player.in_conversation or player.passage != TownPlayer.Passage.NONE or is_instance_valid(door.traveller):
		return
	var direction := Vector3(player.input_direction.x, 0.0, player.input_direction.y)
	if direction.dot(door.approach()) < 0.24 or not player.is_on_floor() or door.depth(player.global_position) < 0.0:
		return
	door.traveller = player
	player.align_to_door(door)

func _door_aligned(door: SchoolDoor, player: TownPlayer) -> void:
	var with_grip := door.can_grip()
	_play_school_door(player.peer_id, door.name, with_grip)
	_play_school_door.rpc(player.peer_id, door.name, with_grip)

func _door_walking(door: SchoolDoor, player: TownPlayer) -> void:
	_begin_school_crossing(player.peer_id, door.name)
	_begin_school_crossing.rpc(player.peer_id, door.name)

func _finish_school_crossing(door: SchoolDoor, player: TownPlayer) -> void:
	if door.traveller != player or door.depth(player.global_position) > SchoolDoor.PORTAL_DEPTH:
		return
	door.traveller = null
	var id := player.peer_id
	var target := door.destination
	var yaw := wrapf(target.rotation.y + PI, -PI, PI)
	var open_arrival_leaf := not is_instance_valid(target.traveller)
	_move_through_door(id, target.name, target.arrival(), yaw, snapshot_sequence, open_arrival_leaf)
	_move_through_door.rpc(id, target.name, target.arrival(), yaw, snapshot_sequence, open_arrival_leaf)

func _abort_school_crossing(door: SchoolDoor, player: TownPlayer) -> void:
	door.traveller = null
	_cancel_school_crossing(player.peer_id)
	_cancel_school_crossing.rpc(player.peer_id)

@rpc("authority", "call_remote", "reliable", 0)
func _play_school_door(id: int, door_id: StringName, with_grip: bool) -> void:
	if school == null or not players.has(id) or not school.doors.has(door_id):
		return
	var door := school.doors[door_id]
	players[id].begin_school_door(door, with_grip, SchoolCampus.DOOR_MOTION)
	door.swing_open(with_grip)

@rpc("authority", "call_remote", "reliable", 0)
func _begin_school_crossing(id: int, door_id: StringName) -> void:
	if school == null or not players.has(id) or not school.doors.has(door_id):
		return
	var door := school.doors[door_id]
	players[id].begin_crossing_door(door)
	if id == multiplayer.get_unique_id():
		school.threshold_fade.track(players[id], door)

@rpc("authority", "call_remote", "reliable", 0)
func _cancel_school_crossing(id: int) -> void:
	if school == null or not players.has(id):
		return
	players[id].cancel_school_door()
	if id == multiplayer.get_unique_id():
		school.threshold_fade.reveal_room()

@rpc("authority", "call_remote", "reliable", 0)
func _move_through_door(id: int, door_id: StringName, at: Vector3, yaw: float, sequence: int, open_arrival_leaf: bool) -> void:
	if school == null or not players.has(id) or not school.doors.has(door_id):
		return
	var door := school.doors[door_id]
	var room := door.room_id
	if open_arrival_leaf:
		door.swing_open(false, true)
	var player := players[id]
	var is_local := id == multiplayer.get_unique_id()
	if is_local:
		school.threshold_fade.conceal()
	player.arrive_in_room(room, at, yaw, sequence)
	if is_local:
		player.camera_rig.frame_room(yaw, room != SchoolCampus.COURTYARD)
		school.show_local_room(room)
		school.threshold_fade.reveal_room()
		notice_received.emit(SchoolCampus.room_title(room))

func request_interaction(entity: String) -> void:
	if multiplayer.is_server():
		_accept_interaction(1, entity)
	else:
		_interaction_request.rpc_id(1, entity)

@rpc("any_peer", "call_remote", "reliable", 0)
func _interaction_request(entity: String) -> void:
	if multiplayer.is_server():
		_accept_interaction(multiplayer.get_remote_sender_id(), entity)

func _accept_interaction(sender: int, entity: String) -> void:
	if not players.has(sender) or entity.length() > 64 or conversations.has(sender):
		return
	if players[sender].story_locked or players[sender].passage != TownPlayer.Passage.NONE:
		return
	var now: int = Time.get_ticks_msec()
	if now - request_times.get(sender, -1000) < 300:
		return
	request_times[sender] = now
	for child: Node in world.get_children():
		if child is TownInteractable and child.entity_id == entity:
			var player: TownPlayer = players[sender]
			if player.position.distance_to(child.position) > InteractionProbe.REACH:
				return
			var query := PhysicsRayQueryParameters3D.create(player.position + Vector3.UP, child.position + child.interaction_offset, 1)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty() and hit.collider != child:
				return
			player.begin_interaction()
			if not child.conversation_id.is_empty():
				if not player.is_on_floor() or not player.stance.can_stand():
					return
				_conversation_state(sender, child.entity_id, DialogueEntry.Speaker.NONE)
				_conversation_state.rpc(sender, child.entity_id, DialogueEntry.Speaker.NONE)
				if sender == 1:
					_dialogue_result(child.conversation_id)
				else:
					_dialogue_result.rpc_id(sender, child.conversation_id)
				return
			if sender == 1:
				_interaction_result(child.message)
			else:
				_interaction_result.rpc_id(sender, child.message)
			return

@rpc("authority", "call_remote", "reliable", 0)
func _interaction_result(message: String) -> void:
	notice_received.emit(message)

@rpc("authority", "call_remote", "reliable", 0)
func _dialogue_result(conversation_id: StringName) -> void:
	dialogue_requested.emit(conversation_id)

func block_local_controls(blocked: bool) -> void:
	var was_blocked := local_controls_blocked
	local_controls_blocked = blocked
	if blocked:
		local_crouch_requested = false
		if uses_touch():
			touch_controls.set_active(false, touch_controls.showing_editor_button)
	elif was_blocked and ready_for_input:
		if multiplayer.is_server():
			_finish_conversation(1)
		else:
			_end_conversation.rpc_id(1)
	var player := local_player()
	if player != null and player.camera_rig != null:
		player.camera_rig.input_enabled = not blocked

@rpc("any_peer", "call_remote", "reliable", 0)
func _end_conversation() -> void:
	if multiplayer.is_server():
		_finish_conversation(multiplayer.get_remote_sender_id())

func _finish_conversation(sender: int) -> void:
	if not conversations.has(sender):
		return
	_conversation_ended(sender)
	_conversation_ended.rpc(sender)

@rpc("authority", "call_remote", "reliable", 0)
func _conversation_ended(sender: int) -> void:
	conversations.erase(sender)
	conversation_speakers.erase(sender)
	if sender == multiplayer.get_unique_id():
		local_speaker_role = DialogueEntry.Speaker.NONE
	if players.has(sender):
		players[sender].set_conversation(null, false)
	_refresh_conversation_poses()

@rpc("authority", "call_remote", "reliable", 0)
func _conversation_state(reader: int, entity: String, role: int) -> void:
	conversations[reader] = entity
	conversation_speakers[reader] = role
	_refresh_conversation_poses()

func set_dialogue_speaker(role: int) -> void:
	if role not in [DialogueEntry.Speaker.NONE, DialogueEntry.Speaker.NPC, DialogueEntry.Speaker.PLAYER]:
		return
	var sender := multiplayer.get_unique_id()
	if not ready_for_input or not conversations.has(sender):
		return
	local_speaker_role = role
	if multiplayer.is_server():
		_accept_speaker(sender, role)
	else:
		# Immediate local performance; reliable echo cannot rewind the local view.
		_refresh_conversation_poses()
		_speaker_request.rpc_id(1, role)

@rpc("any_peer", "call_remote", "reliable", 0)
func _speaker_request(role: int) -> void:
	if multiplayer.is_server():
		_accept_speaker(multiplayer.get_remote_sender_id(), role)

func _accept_speaker(sender: int, role: int) -> void:
	if not conversations.has(sender) or role not in [DialogueEntry.Speaker.NONE, DialogueEntry.Speaker.NPC, DialogueEntry.Speaker.PLAYER]:
		return
	if conversation_speakers[sender] == role:
		return
	_conversation_state(sender, conversations[sender], role)
	_conversation_state.rpc(sender, conversations[sender], role)

func _refresh_conversation_poses() -> void:
	if not is_instance_valid(world):
		return
	var readers := conversations.keys()
	readers.sort()
	for child: Node in world.get_children():
		if not child is TownInteractable or child.conversation_id.is_empty():
			continue
		var focused_reader := 0
		for id: int in readers:
			if conversations[id] != child.entity_id or not players.has(id):
				continue
			var role: int = local_speaker_role if id == multiplayer.get_unique_id() else conversation_speakers[id]
			players[id].set_conversation(child, role == DialogueEntry.Speaker.PLAYER)
			if focused_reader == 0 or id == multiplayer.get_unique_id():
				focused_reader = id
		if focused_reader == 0:
			child.set_conversation(null, false)
		else:
			var role: int = local_speaker_role if focused_reader == multiplayer.get_unique_id() else conversation_speakers[focused_reader]
			# A local VN keeps its own counterpart; observers use the lowest peer ID.
			child.set_conversation(players[focused_reader], role == DialogueEntry.Speaker.NPC)
