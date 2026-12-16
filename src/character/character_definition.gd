class_name CharacterDefinition
extends Resource
## Gameplay and portrait assets share an identity, never a rendering pipeline.
@export var identity_id: StringName = &"student_default"
@export var display_name: String = "Student"
@export var gameplay_model: PackedScene
@export var model_scale: float = 1.0
@export var model_offset: Vector3 = Vector3.ZERO
@export var model_yaw_degrees: float = 0.0
## Names can include GLB library prefixes, e.g. "movement/Walk".
@export var animation_names: Dictionary[String, String] = {
	"idle": "Idle", "walk": "Walk", "run": "Run", "jump": "Jump", "interaction": "Interact",
	"jump_run": "Jump", "crouch_idle": "Idle", "crouch_walk": "Walk", "talk": "Idle"
}
@export var animation_player_path: NodePath
## Optional friendly resting expression for models with a supported smile target.
@export_range(0.0, 0.6, 0.01) var rest_smile: float = 0.0
## Optional baked skeletal clips, loaded without instantiating source FBX scenes.
@export var authored_animations: AnimationLibrary
## Local scripted actions, separate from replicated locomotion state strings.
@export var event_animations: Dictionary[String, String] = {}
## Presentation-only torso envelope in unscaled skeleton meters.
@export var arm_clearance_enabled: bool = false
@export_range(0.0, 0.08, 0.001) var arm_clearance_margin: float = 0.018
@export_range(0.01, 0.08, 0.001) var arm_radius: float = 0.035
@export_range(0.5, 1.1, 0.01) var torso_width_ratio: float = 0.85
@export_range(0.0, 15.0, 0.5) var arm_relax_degrees: float = 9.0
## Surface material names containing these tokens receive the corresponding preset.
@export var skin_token: String = "skin"
@export var hair_token: String = "hair"
@export var clothing_token: String = "cloth"
@export var skin_material: ShaderMaterial
@export var hair_material: ShaderMaterial
@export var clothing_material: ShaderMaterial
## Separate high-quality PNG/WebP expressions; not loaded by gameplay presentation.
@export var portrait_expressions: Dictionary[String, Texture2D] = {}
