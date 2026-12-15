extends SceneTree
## Captures the same 3D courtyard as a separate VN background, with no NPC/player.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := preload("res://scenes/world/school_courtyard.tscn").instantiate() as Node3D
	viewport.add_child(world)
	(world.get_node("Classmate") as Node3D).hide()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(8.5, 3.0, 10.5)
	camera.fov = 60
	camera.look_at(Vector3(-1, 3.0, -9))
	camera.current = true
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image().save_png("res://assets/dialogue/art/courtyard.png")
	viewport.free()
	print("COURTYARD_CAPTURE_COMPLETE result=%d" % result)
	quit(0 if result == OK else 1)
