class_name DialogueCamera
extends Node3D
## Requester-local camera for ordinary E conversations. No player roots move.
var active: bool = false
var previous: Camera3D
var camera: CinematicCamera
var male: CharacterPresentation
var female: CharacterPresentation
var role: int = DialogueEntry.Speaker.NONE

func _ready() -> void:
	camera = CinematicCamera.new()
	camera.near = 0.05
	camera.cull_mask = ThirdPersonRig.NAMEPLATE_LAYER - 1
	add_child(camera)

func begin(player: CharacterPresentation, npc: CharacterPresentation, speaker_role: int) -> void:
	if active:
		return
	previous = get_viewport().get_camera_3d()
	male = player; female = npc; role = speaker_role
	if previous != null:
		camera.global_transform = previous.global_transform
		camera.fov = previous.fov
		camera.initialized = true
	active = true
	camera.make_current()
	camera.frame_dialogue(male, female, role)

func focus(speaker_role: int) -> void:
	role = speaker_role

func end() -> void:
	if not active:
		return
	active = false
	if is_instance_valid(previous):
		previous.make_current()
	else:
		camera.current = false
	male = null; female = null; previous = null

func _process(_delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(male) or not is_instance_valid(female):
		end()
		return
	camera.frame_dialogue(male, female, role)
