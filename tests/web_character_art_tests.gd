extends SceneTree
## Run after Web export; reads the actual remapped ImageTexture compiler outputs.
var checks := 0

func _initialize() -> void:
	for actor: String in ["custom_student", "imported_student_02"]:
		for item: Array in [
			["face_base.png", 2048], ["face_makeup.png", 2048],
			["torso_base.png", 384],
		]:
			var source := "res://assets/characters/%s/textures/%s" % [actor, item[0]]
			var compiled := "res://.godot/web_student_textures/"+source.sha256_text()+".res"
			var image := load(compiled) as Texture2D
			assert(image != null and maxi(image.get_width(), image.get_height()) == item[1], "Wrong compiled dimensions: "+source)
			checks += 1
			print("TEST_PASS web_art_", actor, "_", item[0], "_", image.get_width(), "x", image.get_height())
	print("WEB_CHARACTER_ART_TESTS_COMPLETE checks=", checks)
	quit()
