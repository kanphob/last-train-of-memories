class_name SchoolThresholdFade
extends CanvasLayer
## The local view fades by physical distance to the door, then reveals the destination.
var shade := ColorRect.new()
var traveller: TownPlayer
var threshold: SchoolDoor
var reveal: Tween

func _ready() -> void:
	layer = 30
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.035, 0.05, 0.06, 0.0)

func track(player: TownPlayer, door: SchoolDoor) -> void:
	if reveal != null and reveal.is_valid():
		reveal.kill()
	traveller = player
	threshold = door

func conceal() -> void:
	traveller = null
	threshold = null
	shade.color.a = 1.0

func reveal_room() -> void:
	traveller = null
	threshold = null
	if reveal != null and reveal.is_valid():
		reveal.kill()
	reveal = create_tween().set_trans(Tween.TRANS_SINE)
	reveal.tween_property(shade, "color:a", 0.0, 0.26)

func _process(_delta: float) -> void:
	if is_instance_valid(traveller) and is_instance_valid(threshold):
		var depth := threshold.depth(traveller.global_position)
		shade.color.a = 1.0 - smoothstep(SchoolDoor.PORTAL_DEPTH + 0.03, 0.22, depth)
