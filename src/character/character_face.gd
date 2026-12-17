class_name CharacterFace
extends RefCounted
## Instance-local morph driver. No audio phoneme analysis or networking needed.
var bindings: Array[Dictionary] = []
var expression: String = "neutral"
var age: float = 0.0
var mouth_amount: float = 0.0
var rest_smile: float = 0.0
var expression_strength: float = 0.3
var staged_expression: String = ""
var imported_keys: PackedStringArray = []

func configure(model: Node3D) -> void:
	bindings.clear()
	imported_keys.clear()
	expression = "neutral"
	staged_expression = ""
	rest_smile = 0.0
	mouth_amount = 0.0
	age = 0.0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for index in range(mesh.get_blend_shape_count()):
			var label := str(mesh.mesh.get_blend_shape_name(index)).to_lower()
			var channel: String = ""
			if label in ["talk", "fcl_mth_a"]: channel = "mouth"
			elif label in ["smile", "fcl_all_joy"]: channel = "smile"
			elif label in ["curious", "fcl_brw_surprised"]: channel = "curious"
			elif label in ["concern", "fcl_brw_sorrow"]: channel = "concern"
			elif label.begins_with("aa_"):
				channel = label
				if label not in imported_keys:
					imported_keys.append(label)
			if not channel.is_empty():
				bindings.append({"mesh": mesh, "index": index, "channel": channel})

func update(delta: float, talking: bool, in_conversation: bool) -> void:
	age += delta
	# Two bounded frequencies avoid a uniform chewing loop; reading stops motion.
	var target := (0.24 + 0.22*sin(age*17.0) + 0.12*sin(age*29.0)) if talking else 0.0
	mouth_amount = lerpf(mouth_amount, clampf(target, 0.0, 0.58), 1.0-exp(-22.0*delta))
	var key := expression if in_conversation else staged_expression
	for binding: Dictionary in bindings:
		var mesh: MeshInstance3D = binding["mesh"]
		var index: int = binding["index"]
		var desired: float = 0.0
		match binding["channel"]:
			"mouth": desired = mouth_amount
			"smile":
				if key in ["greeting", "happy", "smile"]:
					desired = clampf(0.55+rest_smile*.45, 0.0, 0.85)
				elif key in ["mysterious", "concern", "sad"]:
					desired = minf(rest_smile, 0.06)
				elif key in imported_keys:
					desired = rest_smile * (1.0 - clampf(expression_strength, 0.0, 1.0))
				else:
					desired = rest_smile
			"curious": desired = 0.65 if key in ["curious", "surprised"] else 0.0
			"concern": desired = 0.55 if key in ["mysterious", "concern", "sad"] else 0.0
			_:
				if binding["channel"] == key:
					desired = clampf(expression_strength, 0.0, 1.0)
		# Mouth amount is already smoothed above. Filtering it a second time
		# weakens visible syllables and leaves a long open-mouth tail on narration.
		var blend := 1.0 if binding["channel"] == "mouth" else 1.0-exp(-10.0*delta)
		mesh.set_blend_shape_value(index, lerpf(mesh.get_blend_shape_value(index), desired, blend))
