extends Node
## WebGL's limited tone mapping needs a lower light budget than Forward+.
## Work on this scene instance only; desktop source resources stay unchanged.
func _ready() -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	var environment_node := get_parent().get_node("Lighting/MorningEnvironment") as WorldEnvironment
	var environment := environment_node.environment.duplicate() as Environment
	environment.ambient_light_energy = 0.35
	environment.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
	environment.tonemap_exposure = 0.8
	environment.glow_enabled = false
	environment_node.environment = environment
	var sun := get_parent().get_node("Lighting/MorningSun") as DirectionalLight3D
	sun.light_energy = 0.65
