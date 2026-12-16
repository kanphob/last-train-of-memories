class_name CharacterPresentation
extends Node3D
## Local animation component. Never moves the physics root or sends bone transforms.
signal state_changed(state: String)
const STATES: Array[String] = ["idle", "walk", "run", "jump", "jump_run", "crouch_idle", "crouch_walk", "talk", "interaction"]
const LOOPING_STATES: Array[String] = ["idle", "walk", "run", "crouch_idle", "crouch_walk", "talk"]
@export var definition: CharacterDefinition
@export_range(0.05, 0.5, 0.01) var conversation_blend_time: float = 0.24
@export_range(1.0, 20.0, 0.5) var conversation_turn_speed: float = 8.0
var model: Node3D
var animator: AnimationPlayer
var state: String = ""
var missing_states: Array[String] = []
var is_fallback: bool = false
var conversation_active: bool = false
var conversation_speaking: bool = false
var conversation_target: Node3D
var requested_state: String = "idle"
var resting_yaw: float = 0.0
var restoring_yaw: bool = false
var current_action: StringName
var current_action_speed: float = 1.0
var face := CharacterFace.new()

func _ready() -> void:
	rebuild()

func rebuild() -> void:
	if model != null:
		remove_child(model)
		model.queue_free()
	animator = null
	state = ""
	current_action = &""
	missing_states.clear()
	is_fallback = definition == null or definition.gameplay_model == null
	if not is_fallback:
		var instance := definition.gameplay_model.instantiate()
		model = instance as Node3D
		if model == null:
			instance.free()
			push_error("Character model must have a Node3D root; using fallback")
			is_fallback = true
	if is_fallback:
		_build_fallback()
	else:
		add_child(model)
		model.scale = Vector3.ONE * definition.model_scale
		model.position = definition.model_offset
		model.rotation_degrees.y = definition.model_yaw_degrees
		if not definition.animation_player_path.is_empty():
			animator = model.get_node_or_null(definition.animation_player_path) as AnimationPlayer
		else:
			animator = _find_animator(model)
		_apply_materials(model)
		if animator != null and definition.authored_animations != null:
			animator.add_animation_library("authored", definition.authored_animations)
		_configure_loops()
		_install_arm_clearance()
	face.configure(model)
	face.rest_smile = definition.rest_smile if definition != null else 0.0
	for candidate: String in STATES:
		if animator == null or not animator.has_animation(_clip(candidate)):
			missing_states.append(candidate)
	if not is_fallback and not missing_states.is_empty():
		push_warning("Character %s missing animations: %s" % [definition.identity_id, missing_states])
	set_state("idle")

func set_state(next: String) -> void:
	if next not in STATES:
		next = "idle"
	requested_state = next
	_play_state(("talk" if conversation_speaking else "idle") if conversation_active else next)

func _play_state(next: String) -> void:
	if next == state and current_action.is_empty():
		return
	current_action = &""
	var blend := conversation_blend_time if conversation_active or state == "talk" or next == "talk" else 0.12
	state = next
	if animator != null:
		var clip := _clip(state)
		if not animator.has_animation(clip):
			clip = _clip("idle")
		if animator.has_animation(clip):
			animator.play(clip, blend)
		else:
			animator.stop()
	state_changed.emit(state)

func play_action(action: StringName, playback_speed: float = 1.0, from_end: bool = false) -> bool:
	if not is_finite(playback_speed) or is_zero_approx(playback_speed):
		return false
	if definition == null or animator == null:
		return false
	var clip: String = definition.event_animations.get(str(action), "")
	if clip.is_empty() or not animator.has_animation(clip):
		return false
	if current_action == action and is_equal_approx(current_action_speed, playback_speed):
		return true
	current_action = action
	current_action_speed = playback_speed
	animator.play(clip, conversation_blend_time, playback_speed, from_end)
	return true

func set_conversation_pose(target: Node3D, speaking: bool, restore_facing: bool = false) -> void:
	var was_active := conversation_active
	if target != null and not conversation_active:
		resting_yaw = rotation.y
	conversation_active = target != null
	conversation_target = target
	conversation_speaking = speaking and conversation_active
	if conversation_active:
		restoring_yaw = false
	elif was_active:
		restoring_yaw = restore_facing
	_play_state(("talk" if conversation_speaking else "idle") if conversation_active else requested_state)

func _process(delta: float) -> void:
	face.update(delta, state == "talk", conversation_active or state == "talk")
	if conversation_active and is_instance_valid(conversation_target):
		# Turn only the visual pivot, preserving feet, physics root and camera.
		var direction := (get_parent() as Node3D).to_local(conversation_target.global_position) - position
		direction.y = 0.0
		if direction.length_squared() > 0.001:
			var yaw := atan2(-direction.x, -direction.z)
			rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-conversation_turn_speed * delta))
	elif restoring_yaw:
		rotation.y = lerp_angle(rotation.y, resting_yaw, 1.0 - exp(-conversation_turn_speed * delta))
		if absf(angle_difference(rotation.y, resting_yaw)) < 0.001:
			rotation.y = resting_yaw
			restoring_yaw = false

func _clip(key: String) -> String:
	return key if is_fallback else definition.animation_names.get(key, "")

func _install_arm_clearance() -> void:
	if not definition.arm_clearance_enabled or not model.has_meta("humanoid_bones"):
		return
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var correction := ArmClearance.new()
	correction.name = "ArmClearance"
	correction.bone_names = model.get_meta("humanoid_bones")
	correction.margin = definition.arm_clearance_margin
	correction.arm_radius = definition.arm_radius
	correction.width_ratio = definition.torso_width_ratio
	correction.relax_degrees = definition.arm_relax_degrees
	skeletons[0].add_child(correction)

func _find_animator(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found := _find_animator(child)
		if found != null:
			return found
	return null

func _configure_loops() -> void:
	if animator == null:
		return
	# Imported resources may be shared by several avatars; edit private libraries.
	for library_name: StringName in animator.get_animation_library_list():
		var library := animator.get_animation_library(library_name).duplicate(true) as AnimationLibrary
		animator.remove_animation_library(library_name)
		animator.add_animation_library(library_name, library)
	for key: String in STATES:
		if animator.has_animation(_clip(key)):
			animator.get_animation(_clip(key)).loop_mode = Animation.LOOP_LINEAR if key in LOOPING_STATES else Animation.LOOP_NONE

func _apply_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null:
			for surface in range(mesh_node.mesh.get_surface_count()):
				var original := mesh_node.get_active_material(surface)
				if original == null:
					continue
				var label := original.resource_name.to_lower()
				var replacement: ShaderMaterial
				if not definition.skin_token.is_empty() and label.contains(definition.skin_token.to_lower()):
					replacement = definition.skin_material
				elif not definition.hair_token.is_empty() and label.contains(definition.hair_token.to_lower()):
					replacement = definition.hair_material
				elif not definition.clothing_token.is_empty() and label.contains(definition.clothing_token.to_lower()):
					replacement = definition.clothing_material
				if replacement != null:
					mesh_node.set_surface_override_material(surface, replacement)
	for child: Node in node.get_children():
		_apply_materials(child)

func _build_fallback() -> void:
	# One marker mesh, deliberately not a human assembled from primitive parts.
	model = Node3D.new()
	model.name = "Fallback"
	add_child(model)
	var body := MeshInstance3D.new()
	body.name = "Marker"
	body.position.y = 0.9
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.32
	mesh.height = 1.8
	body.mesh = mesh
	body.material_override = preload("res://assets/materials/clothing.tres")
	model.add_child(body)
	animator = AnimationPlayer.new()
	model.add_child(animator)
	var library := AnimationLibrary.new()
	for key: String in STATES:
		var animation := Animation.new()
		animation.length = 0.8 if key != "run" else 0.45
		animation.loop_mode = Animation.LOOP_LINEAR if key in LOOPING_STATES else Animation.LOOP_NONE
		var track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, NodePath("Marker:position:y"))
		var lift: float = 0.015 if key == "idle" else 0.06
		animation.track_insert_key(track, 0.0, 0.9)
		animation.track_insert_key(track, animation.length * 0.5, 0.9 + lift)
		animation.track_insert_key(track, animation.length, 0.9)
		var tilt := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(tilt, NodePath("Marker:rotation:x"))
		var angle: float = -0.18 if key == "run" else (0.22 if key == "interaction" else 0.0)
		animation.track_insert_key(tilt, 0.0, 0.0)
		animation.track_insert_key(tilt, animation.length * 0.5, angle)
		animation.track_insert_key(tilt, animation.length, 0.0)
		library.add_animation(key, animation)
	animator.add_animation_library("", library)
