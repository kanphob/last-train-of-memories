extends SceneTree
## Checks the actual pose at zero elapsed blend time, not just clip names.
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _rotations(skeleton: Skeleton3D) -> Array[Quaternion]:
	var result: Array[Quaternion] = []
	for bone in range(skeleton.get_bone_count()):
		result.append(skeleton.get_bone_pose_rotation(bone))
	return result

func _difference(before: Array[Quaternion], after: Array[Quaternion]) -> float:
	var maximum := 0.0
	for bone in range(before.size()):
		maximum = maxf(maximum, before[bone].angle_to(after[bone]))
	return maximum

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var target := Node3D.new()
	stage.add_child(target)
	target.position = Vector3(2, 0, 2)
	for avatar: String in ["male", "female"]:
		var view := CharacterPresentation.new()
		view.definition = load("res://assets/characters/%s_student.tres" % avatar).duplicate() as CharacterDefinition
		# Inspect the animation crossfade before the separately-tested modifier.
		view.definition.arm_clearance_enabled = false
		stage.add_child(view)
		var skeleton := view.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		view.animator.advance(0.5)
		var before := _rotations(skeleton)
		view.set_conversation_pose(target, true, true)
		view.animator.advance(0.0)
		_check(_difference(before, _rotations(skeleton)) < 0.002, avatar + "_idle_to_talk_no_pose_snap")
		view.animator.advance(view.conversation_blend_time * 0.5)
		_check(_difference(before, _rotations(skeleton)) > 0.01, avatar + "_blend_progresses")
		view.animator.advance(view.conversation_blend_time)
		before = _rotations(skeleton)
		view.set_conversation_pose(target, false, true)
		view.animator.advance(0.0)
		_check(_difference(before, _rotations(skeleton)) < 0.002, avatar + "_talk_to_idle_no_pose_snap")
		view.animator.advance(view.conversation_blend_time + 0.01)
		_check(view.state == "idle" and not view.conversation_speaking, avatar + "_listener_settles_to_idle")
		view.rotation.y = 0.0
		view._process(0.03)
		_check(absf(view.rotation.y) > 0.01 and absf(view.rotation.y) < 1.0, avatar + "_turn_has_intermediate_angle")
		view._process(1.0)
		_check((-view.global_basis.z).dot(target.position.normalized()) > 0.999, avatar + "_turn_faces_partner")
		view.set_conversation_pose(null, false, true)
		view._process(1.0)
		_check(absf(view.rotation.y) < 0.002, avatar + "_npc_restores_original_facing")
		_check(view.position == Vector3.ZERO and view.model.scale.is_equal_approx(Vector3.ONE * view.definition.model_scale), avatar + "_no_root_or_model_normalization_change")
		view.free()
	stage.free()
	print("CONVERSATION_POSE_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)
