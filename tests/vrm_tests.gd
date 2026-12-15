extends SceneTree
var failures: int = 0
var avatars: Array[CharacterPresentation] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if condition:
		print("TEST_PASS " + label)
	else:
		failures += 1
		printerr("TEST_FAIL " + label)

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for key: String in ["female", "male"]:
		var definition := load("res://assets/characters/%s_student.tres" % key) as CharacterDefinition
		var view := CharacterPresentation.new()
		view.definition = definition
		stage.add_child(view)
		view.position.x = -0.65 if key == "female" else 0.65
		avatars.append(view)
		_check(not view.is_fallback and view.missing_states.is_empty(), key + "_model_and_clips")
		var skeleton := view.model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_check(skeleton.get_bone_count() > 50, key + "_skeleton")
		_check(view.model.get_meta("humanoid_bones", {}).size() == 54, key + "_humanoid_map")
		_check(not view.model.get_meta("vrm_meta", {}).is_empty(), key + "_metadata_retained")
		var textured: int = 0
		var alpha_cutouts: int = 0
		var blended: int = 0
		for node: Node in view.model.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := node as MeshInstance3D
			for surface in range(mesh_node.mesh.get_surface_count()):
				var material := mesh_node.get_active_material(surface)
				if material is ShaderMaterial:
					textured += 1 if material.get_shader_parameter("base_texture") is Texture2D else 0
					alpha_cutouts += 1 if material.get_shader_parameter("alpha_cutoff") > 0.0 else 0
				elif material is StandardMaterial3D and material.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
					blended += 1
		print("%s materials: textured=%d cutouts=%d blended=%d" % [key, textured, alpha_cutouts, blended])
		_check(textured >= 8 and alpha_cutouts >= 8 and blended >= 3, key + "_textures_cutouts_blending")
		for motion: String in CharacterPresentation.STATES:
			view.set_state(motion)
			view.animator.advance(0.3)
			_check(view.animator.current_animation == definition.animation_names[motion], key + "_" + motion)
		view.set_state("idle")
		view.animator.advance(0.0)
		skeleton.force_update_all_bone_transforms()
		var shoulder := skeleton.find_bone("J_Bip_L_UpperArm")
		var hand := skeleton.find_bone("J_Bip_L_Hand")
		var hand_drop := skeleton.get_bone_global_pose(shoulder).origin.y - skeleton.get_bone_global_pose(hand).origin.y
		print("%s idle hand drop %.3f m" % [key, hand_drop])
		_check(hand_drop > 0.2, key + "_idle_arms_lowered")
	if DisplayServer.get_name() != "headless":
		_setup_render(stage)
		for motion: String in ["idle", "walk", "interaction", "crouch_idle", "crouch_walk", "jump", "jump_run", "talk"]:
			for view: CharacterPresentation in avatars:
				view.set_state(motion)
			await create_timer(0.35).timeout
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://test-results/vrm_%s.png" % motion) == OK, "capture_" + motion)
		for action: StringName in [&"bump_back", &"pickup", &"carry_books"]:
			for view: CharacterPresentation in avatars:
				view.set_state("idle")
				view.play_action(action)
			await create_timer(0.2 if action == &"bump_back" else 0.45).timeout
			await RenderingServer.frame_post_draw
			_check(root.get_texture().get_image().save_png("res://test-results/vrm_action_%s.png" % action) == OK, "capture_action_" + str(action))
	stage.free()
	print("VRM_TESTS_COMPLETE failures=%d" % failures)
	quit(0 if failures == 0 else 1)

func _setup_render(stage: Node3D) -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("b9cbd4")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("ebedf5")
	environment.environment.ambient_light_energy = 0.7
	stage.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -145, 0)
	light.light_energy = 1.0
	stage.add_child(light)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 1.0, -3.4)
	camera.look_at(Vector3(0, 0.95, 0))
	camera.current = true
