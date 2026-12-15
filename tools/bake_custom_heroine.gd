extends "res://tools/bake_walk_animations.gd"
## Reuse all original motion takes, retargeted to the fitted OBJ skeleton.

func _run() -> void:
	var target := load("res://assets/characters/custom_student/heroine_runtime.tscn").instantiate() as Node3D
	root.add_child(target)
	var skeleton := target.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mapping: Dictionary = target.get_meta("humanoid_bones")
	var library := AnimationLibrary.new()
	for clip: String in CLIPS:
		var source := load(SOURCE_DIR + CLIPS[clip] + ".fbx").instantiate() as Node3D
		root.add_child(source)
		var source_skeleton := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		assert(player.has_animation("mixamo_com"))
		var animation := _bake(target, skeleton, mapping, source_skeleton, player, player.get_animation("mixamo_com"), clip)
		animation.loop_mode = Animation.LOOP_NONE if clip in ONCE_CLIPS else Animation.LOOP_LINEAR
		animation.set_meta("source_file", SOURCE_DIR + CLIPS[clip] + ".fbx")
		animation.set_meta("source_take", "mixamo_com")
		animation.set_meta("retargeted", true)
		library.add_animation(clip, animation)
		print("BAKED custom %s %.3fs %d tracks" % [clip, animation.length, animation.get_track_count()])
		source.free()
	assert(ResourceSaver.save(library, "res://assets/characters/custom_student/heroine_animations.res", ResourceSaver.FLAG_COMPRESS) == OK)
	target.free()
	quit()
