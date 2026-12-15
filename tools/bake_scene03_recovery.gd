extends "res://tools/bake_walk_animations.gd"
## Append staged recovery clips; retain all existing locomotion/talking tracks.
const RECOVERY: Dictionary[String, Dictionary] = {
	"FallForward": {"source": "Tripping (1)", "window": Vector2(.70, 2.10)},
	"GetUp": {"source": "Standing Up", "window": Vector2(2.50, 9.50)},
	"LookBehind": {"source": "Looking Behind", "window": Vector2(0, 4.03)},
	"ShakeHead": {"source": "Shaking Head No", "window": Vector2(0, 1.80)}
}

func _run() -> void:
	for file: String in ["res://assets/characters/male_student.tres", "res://assets/characters/female_student.tres", "res://assets/characters/custom_student/heroine_definition.tres"]:
		var definition := load(file) as CharacterDefinition
		var target := definition.gameplay_model.instantiate() as Node3D
		root.add_child(target)
		var skeleton := target.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var mapping: Dictionary = target.get_meta("humanoid_bones")
		var library := definition.authored_animations.duplicate(true) as AnimationLibrary
		for clip: String in RECOVERY:
			var path := SOURCE_DIR + "school_life/" + str(RECOVERY[clip]["source"]) + ".fbx"
			var source := load(path).instantiate() as Node3D
			root.add_child(source)
			var source_skeleton := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			assert(player.has_animation("mixamo_com"))
			var baked := _bake(target, skeleton, mapping, source_skeleton, player, player.get_animation("mixamo_com"), clip)
			var window: Vector2 = RECOVERY[clip]["window"]
			var animation := _excerpt(baked, window)
			animation.set_meta("source_file", path)
			animation.set_meta("source_take", "mixamo_com")
			animation.set_meta("source_window", window)
			animation.set_meta("source_duration", baked.length)
			animation.set_meta("retargeted", true)
			if library.has_animation(clip): library.remove_animation(clip)
			library.add_animation(clip, animation)
			print("RECOVERY_BAKED %s %s %.3fs" % [definition.identity_id, clip, animation.length])
			source.free()
		assert(ResourceSaver.save(library, definition.authored_animations.resource_path, ResourceSaver.FLAG_COMPRESS) == OK)
		target.free()
	quit()

func _excerpt(source: Animation, window: Vector2) -> Animation:
	var result := Animation.new()
	result.length = window.y-window.x
	result.loop_mode = Animation.LOOP_NONE
	for track in range(source.get_track_count()):
		var type := source.track_get_type(track)
		var output := result.add_track(type)
		result.track_set_path(output, source.track_get_path(track))
		for frame in range(ceili(result.length*30.0)+1):
			var time := minf(result.length, frame/30.0)
			if type == Animation.TYPE_ROTATION_3D:
				result.track_insert_key(output, time, source.rotation_track_interpolate(track, window.x+time))
			else:
				assert(type == Animation.TYPE_POSITION_3D)
				result.track_insert_key(output, time, source.position_track_interpolate(track, window.x+time))
	return result
