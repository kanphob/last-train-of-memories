extends SceneTree
## Prepare static rigging handoff and a separate stylized technical preview.
const BASE: String = "res://assets/characters/scene03_custom/"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(BASE + "exports")
	var imported := load(BASE + "prepared/female_rest.obj") as ArrayMesh
	if imported == null:
		push_error("Import the prepared OBJ first")
		quit(1)
		return
	var model := Node3D.new()
	model.name = "CustomFemaleRigBase"
	model.set_meta("identity_id", "custom_scene03_heroine")
	model.set_meta("rig_ready", false)
	model.set_meta("source_format", "OBJ: geometry and UVs only")
	model.set_meta("replacement_target", "Scene03Stage/Female.definition after rigging")
	root.add_child(model)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = imported.duplicate(true) as ArrayMesh
	body.position.y = -imported.get_aabb().position.y
	model.add_child(body)
	body.owner = model
	for surface in range(body.mesh.get_surface_count()):
		var material := body.mesh.surface_get_material(surface) as StandardMaterial3D
		if material != null:
			material.roughness = 0.65
			material.metallic = 0.0
			material.metallic_specular = 0.2
			# These VaM-specific layers lack their alpha/reflection textures here.
			# Preserve geometry for rigging, keep opaque lash cards off the preview.
			if material.resource_name in ["Eyelashes-1", "Cornea-1", "EyeReflection-1", "Tear-1"]:
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color.a = 0.0
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_scene(model, state)
	if error == OK:
		error = document.write_to_filesystem(state, BASE + "exports/female_rig_base.glb")
	if error != OK:
		push_error("Static GLB export failed: " + error_string(error))
		quit(1)
		return
	var packed := PackedScene.new()
	packed.pack(model)
	ResourceSaver.save(packed, BASE + "female_rig_base.tscn")
	# The preview uses the game's soft skin shader. The handoff GLB keeps PBR.
	for surface in range(body.mesh.get_surface_count()):
		var original := body.mesh.surface_get_material(surface) as StandardMaterial3D
		if original == null or original.albedo_texture == null or original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var toon := preload("res://assets/materials/skin.tres").duplicate() as ShaderMaterial
		toon.resource_name = original.resource_name
		toon.set_shader_parameter("use_base_texture", true)
		toon.set_shader_parameter("base_texture", original.albedo_texture)
		toon.set_shader_parameter("base_color", Color.WHITE)
		body.set_surface_override_material(surface, toon)
	packed = PackedScene.new()
	packed.pack(model)
	ResourceSaver.save(packed, BASE + "female_stylized_preview.tscn")
	print("CUSTOM_FEMALE_BUILT surfaces=%d height=%.3f rig_ready=false" % [body.mesh.get_surface_count(), imported.get_aabb().size.y])
	model.free()
	quit()
