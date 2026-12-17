class_name OpeningAuthority
extends Node
## Host-owned, connection-scoped Scene 03 progression and one-time entitlement.
signal phase_received(run_id: int, phase: int)
signal rejected(reason: String)
enum Phase { INTRO, DIALOGUE, DEPARTURE, COMPLETE }
enum Command { INTRO_DONE, CHOOSE, DIALOGUE_DONE, PICKUP, CANCEL }
const CHOICES: Array[StringName] = [&"help", &"confront", &"late", &"concern"]
const PACING: Scene03Pacing = preload("res://assets/story/scene03_pacing.tres")
class Run:
	var id: int
	var phase: int = Phase.INTRO
	var since: int
	var choice: StringName
var runs: Dictionary[int, Run] = {}
var next_id: int = 0
var local_run_id: int = 0
var local_phase: int = -1
@onready var session: TownSession = get_parent() as TownSession

func request_start() -> void:
	if not session.ready_for_input:
		return
	if multiplayer.is_server():
		_accept_start(1)
	else:
		_start_request.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable", 0)
func _start_request() -> void:
	if multiplayer.is_server():
		_accept_start(multiplayer.get_remote_sender_id())

func _accept_start(peer: int) -> void:
	if not session.players.has(peer) or session.conversations.has(peer):
		_deny(peer, "จบบทสนทนาปัจจุบันก่อนเริ่มฉากเปิด")
		return
	var player := session.players[peer]
	if player.room_id != SchoolCampus.COURTYARD or player.passage != TownPlayer.Passage.NONE:
		_deny(peer, "กลับไปที่ลานโรงเรียนก่อนเริ่มฉากเปิด")
		return
	if runs.has(peer):
		_deny(peer, "ฉากเปิดนี้เริ่มไปแล้ว หรือได้รับไอเทมแล้วในเซสชันนี้")
		return
	next_id += 1
	var run := Run.new()
	run.id = next_id
	run.since = Time.get_ticks_msec()
	runs[peer] = run
	session.players[peer].set_story_locked(true)
	_send_phase(peer)

func command(action: int, choice: StringName = &"") -> void:
	if not session.ready_for_input or local_run_id <= 0:
		return
	if multiplayer.is_server():
		_accept_command(1, local_run_id, action, choice)
	else:
		_command_request.rpc_id(1, local_run_id, action, choice)

@rpc("any_peer", "call_remote", "reliable", 0)
func _command_request(run_id: int, action: int, choice: StringName) -> void:
	if multiplayer.is_server():
		_accept_command(multiplayer.get_remote_sender_id(), run_id, action, choice)

func _accept_command(peer: int, run_id: int, action: int, choice: StringName) -> void:
	if not session.players.has(peer) or not runs.has(peer):
		return
	var run := runs[peer]
	if run.id != run_id or run.phase == Phase.COMPLETE:
		return
	if action == Command.CANCEL:
		runs.erase(peer)
		session.players[peer].set_story_locked(false)
		_send_cancel(peer)
		return
	var elapsed := Time.get_ticks_msec() - run.since
	match action:
		Command.INTRO_DONE:
			if run.phase != Phase.INTRO or elapsed < int(PACING.intro_duration * 1000.0):
				return
			run.phase = Phase.DIALOGUE
		Command.CHOOSE:
			if run.phase == Phase.DIALOGUE and run.choice.is_empty() and choice in CHOICES:
				run.choice = choice
			return
		Command.DIALOGUE_DONE:
			if run.phase != Phase.DIALOGUE or run.choice.is_empty():
				return
			run.phase = Phase.DEPARTURE
		Command.PICKUP:
			if run.phase != Phase.DEPARTURE or elapsed < int(PACING.departure_duration * 1000.0):
				return
			if not session.inventory.grant_opening_reward(peer):
				return
			run.phase = Phase.COMPLETE
			session.players[peer].set_story_locked(false)
		_:
			return
	run.since = Time.get_ticks_msec()
	_send_phase(peer)

func _send_phase(peer: int) -> void:
	var run := runs[peer]
	if peer == multiplayer.get_unique_id():
		_phase(run.id, run.phase)
	else:
		_phase.rpc_id(peer, run.id, run.phase)

@rpc("authority", "call_remote", "reliable", 0)
func _phase(run_id: int, phase: int) -> void:
	local_run_id = run_id
	local_phase = phase
	phase_received.emit(run_id, phase)

func _deny(peer: int, reason: String) -> void:
	if peer == multiplayer.get_unique_id():
		_rejected(reason)
	elif session.players.has(peer):
		_rejected.rpc_id(peer, reason)

@rpc("authority", "call_remote", "reliable", 0)
func _rejected(reason: String) -> void:
	rejected.emit(reason)

func _send_cancel(peer: int) -> void:
	if peer == multiplayer.get_unique_id():
		_phase(0, -1)
	else:
		_phase.rpc_id(peer, 0, -1)

func forget_player(peer: int) -> void:
	runs.erase(peer)

func clear() -> void:
	runs.clear()
	local_run_id = 0
	local_phase = -1
