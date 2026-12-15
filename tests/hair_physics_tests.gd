extends SceneTree
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("TEST_PASS " if ok else "TEST_FAIL ") + label)
	if not ok: failures += 1

func _test_rig(fps: int) -> Dictionary:
	var spring := StudentSpringHair.new()
	var chain := HairChainSimulator.new()
	chain.configure(PackedVector3Array([Vector3(.09,1.74,-.10),Vector3(.12,1.65,-.14),Vector3(.15,1.55,-.16),Vector3(.15,1.43,-.17)]), "tail")
	var profile := load("res://assets/characters/custom_student/hair_physics_profile.tres") as HairSpringProfile
	profile.configure(chain, "tail")
	spring.chains.append(chain)
	var peak := 0.0
	var finite := true
	var error := 0.0
	var min_collider := 100.0
	var previous_tip := Vector3.ZERO
	var final_velocity := 0.0
	for frame in range(fps*7):
		var age := float(frame+1)/fps
		var x := 0.0 if age < 1.0 else (minf(age-1.0, 1.0)*.6)
		var jump := 0.0
		if age > 2.0 and age < 3.0: jump = 2.8*(age-2.0)*(3.0-age)
		var turn := 0.4*smoothstep(3.0, 3.8, age)
		var target := Transform3D(Basis(Vector3.UP, turn), Vector3(x,jump,0))
		spring.simulate_frame(target, target, 1.0/fps)
		var tip := chain.positions[-1]
		peak = maxf(peak, tip.distance_to(target*chain.rest[-1]))
		for i in range(chain.positions.size()):
			finite = finite and chain.positions[i].is_finite() and chain.positions[i].length() < 5.0
			if i > 0:
				error = maxf(error, absf(chain.positions[i].distance_to(chain.positions[i-1])-chain.lengths[i-1]))
				var head_unit := (target.affine_inverse()*chain.positions[i]-Vector3(0,1.688,-.005))/Vector3(.082,.109,.094)
				min_collider = minf(min_collider, head_unit.length())
		if frame == fps*7-1: final_velocity = tip.distance_to(previous_tip)*fps
		previous_tip = tip
	var result := {"tip":chain.positions[-1],"peak":peak,"finite":finite,"error":error,"velocity":final_velocity,"collision":min_collider}
	var before := spring.reset_count
	spring.simulate_frame(Transform3D(Basis.IDENTITY, Vector3(4,0,0)), Transform3D(Basis.IDENTITY,Vector3(4,0,0)), 1.0/fps)
	result["teleport"] = spring.reset_count == before+1 and chain.positions[-1].distance_to(Vector3(4,0,0)+chain.rest[-1]) < .01
	spring.simulate_frame(Transform3D.IDENTITY, Transform3D.IDENTITY, 1.0)
	result["hitch"] = spring.last_step_count <= 8 and chain.positions[-1].is_finite()
	spring.free()
	return result

func _run() -> void:
	var helper := StudentSpringHair.new()
	var collider_frame := Transform3D(Basis(Vector3.UP,0.4),Vector3(.4,.2,-.5))
	for shape: Dictionary in [{"id":"head","center":Vector3(0,1.688,0),"radius":Vector3(.079,.106,.091)},{"id":"chest","center":Vector3(0,1.39,0),"radius":Vector3(.205,.16,.108)},{"id":"ear","center":Vector3(.083,1.655,-.012),"radius":Vector3(.016,.027,.016)}]:
		var collider := helper._collider(collider_frame,shape["center"],shape["radius"])
		var projected := HairChainSimulator.project_outside(collider_frame*shape["center"],collider)
		var unit: Vector3 = (collider["inverse"]*projected-collider["center"])/collider["radius"]
		_check(projected.is_finite() and unit.length() >= .999, str(shape["id"])+"_collision_ejects_interior_particle_in_rotated_frame")
	helper.free()
	var results: Array[Dictionary] = []
	for fps in [30,60,120]:
		var result := _test_rig(fps)
		print("HAIR_METRICS ",fps," ",result)
		_check(result["finite"], "finite_particles_"+str(fps))
		_check(result["peak"] > .012, "responds_to_walk_jump_turn_"+str(fps))
		_check(result["error"] < .006, "segment_lengths_bounded_"+str(fps))
		_check(result["collision"] >= .97, "head_collision_"+str(fps))
		_check(result["velocity"] < .01, "settles_after_stop_"+str(fps))
		_check(result["teleport"] and result["hitch"], "teleport_hitch_reset_"+str(fps))
		results.append(result)
	_check((results[0]["tip"] as Vector3).distance_to(results[2]["tip"]) < .004, "thirty_vs_one_twenty_fps_consistent")
	_check(absf(results[0]["peak"]-results[2]["peak"]) < .004, "transient_swing_consistent_across_frame_rates")
	var scene := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(scene)
	scene.set_process(false)
	var actor: CharacterPresentation = scene.character
	actor.animator.pause()
	var spring := actor.model.find_child("SpringHair", true, false) as StudentSpringHair
	_check(spring != null and spring.chain_definitions.size() == 11, "packed_runtime_has_eleven_spring_chains")
	var skeleton := spring.get_parent() as Skeleton3D
	spring.active = false
	spring._process_modification_with_delta(1.0/60.0)
	var body_poses: Array[Transform3D] = []
	var body_indices := PackedInt32Array()
	for name: String in actor.model.get_meta("humanoid_bones").values():
		var index := skeleton.find_bone(name)
		body_indices.append(index)
		body_poses.append(skeleton.get_bone_pose(index))
	var moved := false
	for frame in range(90):
		actor.position.x = minf(frame*.01,.40)
		spring._process_modification_with_delta(1.0/60.0)
		for indices: PackedInt32Array in spring.bone_chains:
			moved = moved or skeleton.get_bone_pose_rotation(indices[0]).angle_to(skeleton.get_bone_rest(indices[0]).basis.get_rotation_quaternion()) > .01
	_check(moved, "verlet_particles_drive_real_hair_bones")
	var body_unchanged := true
	for i in range(body_indices.size()): body_unchanged = body_unchanged and skeleton.get_bone_pose(body_indices[i]).is_equal_approx(body_poses[i])
	_check(body_unchanged, "all_original_body_bones_unchanged_by_hair_modifier")
	skeleton.force_update_all_bone_transforms()
	var tip_error := 0.0
	for c in range(spring.chains.size()):
		var end := spring.bone_chains[c][-1]
		var actual := skeleton.global_transform*skeleton.get_bone_global_pose(end).origin
		tip_error = maxf(tip_error, actual.distance_to(spring.chains[c].positions[-1]))
	print("HAIR_BONE_TIP_ERROR=",tip_error)
	_check(tip_error < .012, "deformed_bone_tips_follow_simulated_particles")
	spring.set_simulation_enabled(false)
	var restored := true
	for indices: PackedInt32Array in spring.bone_chains:
		for index in indices: restored = restored and skeleton.get_bone_pose(index).is_equal_approx(skeleton.get_bone_rest(index))
	_check(restored, "disable_physics_restores_authored_hair_pose")
	var other := load("res://scenes/characters/custom_student.tscn").instantiate() as Node3D
	root.add_child(other)
	other.set_process(false); other.character.animator.pause()
	var other_spring := other.character.model.find_child("SpringHair", true, false) as StudentSpringHair
	other_spring.active = false
	other_spring._process_modification_with_delta(1.0/60.0)
	var before := other_spring.chains[0].positions.duplicate()
	spring.set_simulation_enabled(true)
	actor.position.x += .1
	spring._process_modification_with_delta(1.0/60.0)
	_check(other_spring.chains[0].positions == before, "multiple_avatars_have_independent_particle_state")
	other.free()
	scene.free()
	print("HAIR_PHYSICS_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
