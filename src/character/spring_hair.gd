class_name StudentSpringHair
extends SkeletonModifier3D
## Instance-local secondary motion. Never changes world authority or source clips.
const STEP: float = 1.0/120.0
@export var chain_definitions: Array[Dictionary] = []
@export var profile: HairSpringProfile = preload("res://assets/characters/custom_student/hair_physics_profile.tres")
var chains: Array[HairChainSimulator] = []
var bone_chains: Array[PackedInt32Array] = []
var head_index: int = -1
var chest_index: int = -1
var head_rest: Transform3D
var chest_rest: Transform3D
var accumulated: float = 0.0
var last_frame: Transform3D
var ready_state: bool = false
var simulation_enabled: bool = true
var reset_count: int = 0
var last_step_count: int = 0

func _initialize_chains(skeleton: Skeleton3D) -> void:
	head_index = skeleton.find_bone("Student_head")
	chest_index = skeleton.find_bone("Student_upperChest")
	if head_index < 0 or chest_index < 0: return
	head_rest = skeleton.get_bone_global_rest(head_index)
	chest_rest = skeleton.get_bone_global_rest(chest_index)
	for definition: Dictionary in chain_definitions:
		var indices := PackedInt32Array()
		var points := PackedVector3Array()
		for name: String in definition["bones"]:
			var index := skeleton.find_bone(name)
			assert(index >= 0, "Missing hair joint " + name)
			indices.append(index)
			points.append(skeleton.get_bone_global_rest(index).origin)
		var chain := HairChainSimulator.new()
		chain.configure(points, definition["kind"])
		profile.configure(chain, definition["kind"])
		chains.append(chain)
		bone_chains.append(indices)

func _rest_hair(skeleton: Skeleton3D) -> void:
	for indices: PackedInt32Array in bone_chains:
		for index in indices: skeleton.reset_bone_pose(index)

func set_simulation_enabled(enabled: bool) -> void:
	simulation_enabled = enabled
	ready_state = false
	var skeleton := get_skeleton()
	if skeleton != null: _rest_hair(skeleton)

func reset_simulation() -> void:
	ready_state = false
	accumulated = 0.0

func _collider(frame: Transform3D, center: Vector3, radius: Vector3) -> Dictionary:
	return {"frame":frame, "inverse":frame.affine_inverse(), "center":center, "radius":radius+Vector3.ONE*0.003}

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null: return
	if head_index < 0: _initialize_chains(skeleton)
	if head_index < 0 or chains.is_empty(): return
	_rest_hair(skeleton)
	if not simulation_enabled: return
	skeleton.force_update_all_bone_transforms()
	var frame := skeleton.global_transform * skeleton.get_bone_global_pose(head_index) * head_rest.affine_inverse()
	var chest := skeleton.global_transform * skeleton.get_bone_global_pose(chest_index) * chest_rest.affine_inverse()
	simulate_frame(frame, chest, delta)
	_apply_bones(skeleton, frame)

func simulate_frame(frame: Transform3D, chest: Transform3D, delta: float) -> void:
	if not ready_state or delta > 0.25 or frame.origin.distance_to(last_frame.origin) > 1.0:
		for chain: HairChainSimulator in chains: chain.reset(frame)
		last_frame = frame; accumulated = 0.0; ready_state = true; reset_count += 1
	accumulated += clampf(delta, 0.0, 1.0/15.0)
	last_step_count = mini(8, int((accumulated+0.000001)/STEP))
	for step in range(last_step_count):
		var target := last_frame.interpolate_with(frame, float(step+1)/last_step_count)
		var colliders: Array[Dictionary] = [
			_collider(target, Vector3(0,1.688,-0.005), Vector3(0.079,0.106,0.091)),
			_collider(chest, Vector3(0,1.53,0), Vector3(0.050,0.090,0.058)),
			_collider(chest, Vector3(0,1.39,0), Vector3(0.205,0.160,0.108)),
			_collider(target, Vector3(-0.083,1.655,-0.012), Vector3(0.016,0.027,0.016)),
			_collider(target, Vector3(0.083,1.655,-0.012), Vector3(0.016,0.027,0.016))]
		for chain: HairChainSimulator in chains: chain.step(target, colliders, STEP)
		accumulated -= STEP
	last_frame = frame

func _apply_bones(skeleton: Skeleton3D, frame: Transform3D) -> void:
	for c in range(chains.size()):
		var chain := chains[c]
		var indices := bone_chains[c]
		chain.positions[0] = frame*chain.rest[0]
		for i in range(indices.size()-1):
			var index := indices[i]
			skeleton.force_update_all_bone_transforms()
			var pose := skeleton.get_bone_global_pose(index)
			var current := (skeleton.get_bone_global_pose(indices[i+1]).origin-pose.origin).normalized()
			var desired := (skeleton.global_basis.inverse()*(chain.positions[i+1]-chain.positions[i])).normalized()
			if current.is_zero_approx() or desired.is_zero_approx(): continue
			var corrected := Quaternion(current, desired) * pose.basis.get_rotation_quaternion()
			var parent := skeleton.get_bone_parent(index)
			var parent_rotation := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(index, (parent_rotation.inverse()*corrected).normalized())
