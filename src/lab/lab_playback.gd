class_name LabPlayback
extends RefCounted
## Private playback state. Never edits source libraries or authoritative actors.
var actor: CharacterPresentation
var entry: Dictionary = {}
var animation: Animation
var time: float = 0.0
var speed: float = 1.0
var playing: bool = false
var loop: bool = true
var cache: Dictionary[String, Animation] = {}
var error: String = ""

func attach(target: CharacterPresentation) -> void:
	actor = target
	entry.clear()
	cache.clear()
	animation = null
	time = 0.0
	playing = false
	actor.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.animator.advance(0.0)
	actor.animator.pause()

func native_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for name: StringName in actor.animator.get_animation_list():
		if str(name).begins_with("lab/") or name == &"RESET": continue
		result.append({"id": "native:"+str(name), "kind": "native", "label": str(name), "category": "Game-ready", "duration": actor.animator.get_animation(name).length, "native_path": str(name)})
	return result

func select(info: Dictionary, resume_at: float = 0.0, should_play: bool = true) -> bool:
	error = ""
	var key := str(info["id"])
	var selected: Animation = cache.get(key)
	if selected == null:
		var kind: String = info.get("kind", "archive")
		if kind == "native":
			if not actor.animator.has_animation(info["native_path"]):
				error = "Clip is not available on this character"
				return false
			selected = actor.animator.get_animation(info["native_path"]).duplicate(true) as Animation
		elif kind == "vam_pose":
			selected = VamPoseBank.preview(info["pose_id"], actor.model)
		else:
			var motion := load(str(info["path"])) as LabMotion
			if motion != null: selected = LabRetargeter.retarget(motion, actor.model)
		if selected == null:
			error = "Motion could not be retargeted to this model"
			return false
		selected.loop_mode = Animation.LOOP_NONE
		if cache.size() >= 8: cache.erase(cache.keys()[0])
		cache[key] = selected
	actor.set_state("idle")
	actor.current_action = &"lab_preview"
	actor.state = "talk" if str(info["label"]).to_lower().contains("talk") else "idle"
	actor.animator.stop()
	if actor.animator.has_animation_library("lab"): actor.animator.remove_animation_library("lab")
	var library := AnimationLibrary.new()
	library.add_animation("preview", selected)
	actor.animator.add_animation_library("lab", library)
	actor.animator.play("lab/preview", 0.0)
	actor.animator.pause()
	animation = selected
	entry = info.duplicate()
	playing = should_play
	seek(clampf(resume_at, 0.0, selected.length))
	return true

func tick(delta: float) -> void:
	if animation == null or not playing: return
	var next := time+minf(delta, .1)*speed
	if loop and animation.length > 0.0:
		next = fposmod(next, animation.length)
	elif next >= animation.length or next <= 0.0:
		playing = false
	seek(next)

func seek(value: float) -> void:
	if animation == null: return
	time = clampf(value, 0.0, animation.length)
	actor.animator.seek(time, true)
	actor.animator.advance(0.0)
	for spring: Node in actor.model.find_children("SpringHair", "SkeletonModifier3D", true, false):
		if not playing: spring.reset_simulation()

func toggle() -> void:
	if animation == null: return
	if not loop and ((speed > 0.0 and time >= animation.length) or (speed < 0.0 and time <= 0.0)):
		seek(0.0 if speed >= 0.0 else animation.length)
	playing = not playing

func stop() -> void:
	playing = false
	seek(0.0)

func rest() -> void:
	playing = false
	entry.clear()
	animation = null
	time = 0.0
	actor.current_action = &"lab_preview"
	actor.state = "idle"
	actor.animator.stop()
	for skeleton: Skeleton3D in actor.model.find_children("*", "Skeleton3D", true, false):
		skeleton.reset_bone_poses()
	for spring: Node in actor.model.find_children("SpringHair", "SkeletonModifier3D", true, false):
		spring.reset_simulation()
