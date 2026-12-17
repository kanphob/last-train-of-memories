extends "res://tools/bake_scene03_recovery.gd"
## Bake the reach and push beat. The movement motor owns translation between rooms.
const SOURCE := SOURCE_DIR + "doors/Opening Door Inwards.fbx"
const WINDOW := Vector2(2.35, 3.42)
const OUTPUT := "res://assets/animations/school_door_action.res"

func _run() -> void:
	var definition := load("res://assets/characters/male_student.tres") as CharacterDefinition
	var target := definition.gameplay_model.instantiate() as Node3D
	var source := (load(SOURCE) as PackedScene).instantiate() as Node3D
	root.add_child(target)
	root.add_child(source)
	var target_rig := target.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var source_rig := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mixer := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var take := mixer.get_animation(&"mixamo_com")
	var animation := _excerpt(_bake(target, target_rig, target.get_meta("humanoid_bones"), source_rig, mixer, take, "DoorPush"), WINDOW)
	animation.set_meta("source_file", SOURCE)
	animation.set_meta("source_take", "mixamo_com")
	animation.set_meta("source_window", WINDOW)
	animation.set_meta("source_sha256", FileAccess.get_sha256(SOURCE))
	var library := AnimationLibrary.new()
	library.add_animation(&"Push", animation)
	var error := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("SCHOOL_DOOR_BAKED length=%.2f tracks=%d save=%s" % [animation.length, animation.get_track_count(), error_string(error)])
	source.free()
	target.free()
	quit(0 if error == OK else 1)
