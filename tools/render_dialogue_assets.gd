extends SceneTree
## Original model-derived placeholder portrait and courtyard background. No image editing.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/dialogue/art")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(768, 1024)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("f0e6e5")
	environment.environment.ambient_light_energy = 0.8
	stage.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25, -160, 0)
	light.light_energy = 0.9
	stage.add_child(light)
	var avatar := CharacterPresentation.new()
	avatar.definition = load("res://assets/characters/female_student.tres") as CharacterDefinition
	stage.add_child(avatar)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.fov = 36
	camera.position = Vector3(0.12, 1.35, -1.25)
	camera.look_at(Vector3(0, 1.34, 0))
	camera.current = true
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var portrait := viewport.get_texture().get_image()
	if portrait.get_pixel(0, 0).a > 0.01 or portrait.save_png("res://assets/dialogue/art/classmate_neutral.png") != OK:
		push_error("Portrait generation failed")
		quit(1)
		return
	viewport.remove_child(stage)
	stage.free()
	viewport.transparent_bg = false
	viewport.size = Vector2i(1600, 900)
	var world := (load("res://scenes/world/school_courtyard.tscn") as PackedScene).instantiate() as Node3D
	viewport.add_child(world)
	var npc := world.get_node_or_null("Classmate") as Node3D
	if npc != null:
		npc.hide()
	camera = Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(6, 2.2, 7)
	camera.look_at(Vector3(-6, 2.1, -8))
	camera.fov = 65
	camera.current = true
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image().save_png("res://assets/dialogue/art/courtyard.png")
	viewport.free()
	print("DIALOGUE_ART_COMPLETE result=%d" % result)
	quit(0 if result == OK else 1)
