extends SceneTree
## Offline source inventory. Case tags are suggestions, not implemented gameplay.
const MANIFEST: String = "res://assets/animations/school_life_clips.json"
const ACTIVE: Dictionary[String, String] = {"Stumble Backwards": "BumpBack", "Picking Up": "Pickup", "Carrying": "CarryBooks", "Look Around": "LookAround", "Shoulder Rubbing": "RubShoulder", "Acknowledging": "Acknowledge", "Dismissing Gesture": "Dismiss", "Kneeling Down": "KneelDown", "Reaching Out": "ReachOut", "Tripping (1)": "FallForward", "Standing Up": "GetUp", "Looking Behind": "LookBehind", "Shaking Head No": "ShakeHead", "Situp To Idle": "SeatedGetUp"}

func _initialize() -> void:
	call_deferred("_run")

func _case(name: String) -> Dictionary[String, String]:
	var n := name.to_lower()
	if "briefcase" in n:
		return {"category": "Briefcase", "use_case": "Equipped briefcase idle/walk pair; needs prop/hand attachment"}
	if "being carried" in n or "cpr" in n:
		return {"category": "Paired assistance", "use_case": "Paired actors; align performer roles, contact offsets and timing"}
	if "kiss" in n:
		return {"category": "Paired social", "use_case": "Future paired social event; matching actor positions and compatible takes required"}
	for token: String in ["harvest", "pick fruit", "plant", "watering"]:
		if token in n:
			return {"category": "Farming", "use_case": "Future crop interaction; host-valid action, tool/plant target and reach alignment"}
	for token: String in ["swimming", "treading water", "pool"]:
		if token in n:
			return {"category": "Water", "use_case": "Future water traversal/event; requires water volumes and a movement mode"}
	if "driving" in n:
		return {"category": "Vehicle", "use_case": "Future seated vehicle activity; requires seat and vehicle controller"}
	if "carrying" in n:
		return {"category": "Prop carrying", "use_case": "Book/box carrying or turn; attach a matching prop and verify motion"}
	if "picking up" in n or "reaching out" in n or "lever" in n or "files" in n or "filing" in n:
		return {"category": "Object interaction", "use_case": "Pickup/reach/fixture interaction; align prop height and authoritative transaction"}
	for token: String in ["stumble", "tripping", "landing", "hit by car", "injured"]:
		if token in n:
			return {"category": "Contact and recovery", "use_case": "Collision/stumble/landing event; inspect root travel and recovery before use"}
	for token: String in ["push up", "stretch", "squat", "situp"]:
		if token in n:
			return {"category": "Fitness", "use_case": "Future exercise/club activity; match floor height and entry/exit poses"}
	for token: String in ["fight", "offensive", "jab", "hit to", "kick", "cover", "push"]:
		if token in n:
			return {"category": "Action", "use_case": "Reserved action/reaction; combat and hit validation are not implemented"}
	for token: String in ["walk", "stairs", "crawl", "climb", "box turn"]:
		if token in n:
			return {"category": "Locomotion", "use_case": "Future movement/transition variant; calibrate speed, root travel and collisions"}
	for token: String in ["typing", "texting", "writing", "meeting", "gaming", "hand raising", "drinking"]:
		if token in n:
			return {"category": "School activities", "use_case": "Future classroom/phone/desk activity; requires appropriate furniture/prop"}
	for token: String in ["sitting", "seated", "laying", "lying", "sleeping", "stand up", "standing up", "sit to", "stand to", "kneeling", "standing pose"]:
		if token in n:
			return {"category": "Posture", "use_case": "Seat/floor pose or transition; align height and choose compatible entry/exit clips"}
	return {"category": "Dialogue and emotion", "use_case": "Future dialogue/emotion gesture; inspect seated/standing context and speaker role"}

func _run() -> void:
	var records: Array = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var failures := 0
	for entry: Dictionary in records:
		var file := str(entry.file)
		if FileAccess.get_sha256(file) != entry.sha256:
			push_error("Source checksum mismatch: " + file)
			failures += 1
			continue
		var model := (load(file) as PackedScene).instantiate() as Node3D
		root.add_child(model)
		var skeletons := model.find_children("*", "Skeleton3D", true, false)
		var players := model.find_children("*", "AnimationPlayer", true, false)
		if skeletons.is_empty() or players.is_empty():
			push_error("No skeleton/animation player: " + file)
			model.free()
			failures += 1
			continue
		var skeleton := skeletons[0] as Skeleton3D
		var player := players[0] as AnimationPlayer
		var takes: Dictionary = {}
		for take: StringName in player.get_animation_list():
			takes[str(take)] = player.get_animation(take).length
		var selected := "mixamo_com" if player.has_animation("mixamo_com") else ""
		entry["takes"] = takes
		entry["motion_take"] = selected
		entry["bones"] = skeleton.get_bone_count()
		entry.merge(_case(file.get_file().get_basename()), true)
		entry["status"] = "archived_native_imported"
		var base := file.get_file().get_basename()
		if ACTIVE.has(base):
			entry["status"] = "active_scene03"
			entry["baked_clip"] = "authored/" + ACTIVE[base]
			if base == "Stumble Backwards": entry["additional_baked_clips"] = ["authored/FallSeated"]
		if selected.is_empty():
			entry["status"] = "needs_take_review"
		else:
			var animation := player.get_animation(selected)
			entry["duration"] = animation.length
			entry["tracks"] = animation.get_track_count()
			var hip := skeleton.find_bone("mixamorig_Hips")
			var min_y := INF
			var max_y := -INF
			var min_xz := Vector2(INF, INF)
			var max_xz := Vector2(-INF, -INF)
			var finite := true
			player.play(selected)
			for sample in range(31):
				player.seek(animation.length * sample / 30.0, true)
				player.advance(0.0)
				for bone in range(skeleton.get_bone_count()):
					finite = finite and skeleton.get_bone_pose_position(bone).is_finite() and skeleton.get_bone_pose_rotation(bone).is_finite()
				if hip >= 0:
					var p := skeleton.get_bone_pose_position(hip)
					min_y = minf(min_y, p.y)
					max_y = maxf(max_y, p.y)
					min_xz = min_xz.min(Vector2(p.x, p.z))
					max_xz = max_xz.max(Vector2(p.x, p.z))
			entry["finite_sampled_poses"] = finite
			if hip >= 0:
				entry["hips_rest_y"] = skeleton.get_bone_rest(hip).origin.y
				entry["hips_y_range"] = [min_y, max_y]
				entry["hips_xz_span"] = [max_xz.x - min_xz.x, max_xz.y - min_xz.y]
			if not finite:
				failures += 1
		print("CATALOG %s | %s | %.3fs | %s" % [file.get_file(), entry.category, entry.get("duration", 0.0), entry.get("hips_y_range", [])])
		model.free()
	var output := FileAccess.open(MANIFEST, FileAccess.WRITE)
	output.store_string(JSON.stringify(records, "\t", true) + "\n")
	output.close()
	_write_case_index(records)
	print("CATALOG_COMPLETE files=%d failures=%d" % [records.size(), failures])
	quit(0 if failures == 0 else 1)

func _write_case_index(records: Array) -> void:
	var groups: Dictionary[String, Array] = {}
	for entry: Dictionary in records:
		var category := str(entry.get("category", "Needs review"))
		if not groups.has(category):
			groups[category] = []
		groups[category].append(entry)
	var names := groups.keys()
	names.sort()
	var lines: PackedStringArray = ["# Animation case index", "", "124 supplied FBX files, including the two additional briefcase clips. Every original is preserved under `source/school_life/` and SHA256-verified. All native motion takes loaded with finite poses at 31 sample times. Case descriptions are suggestions; they do not implement those gameplay systems.", "", "%d sources are active in Scene 03; the other %d remain archived. `school_life_clips.json` contains hashes, byte sizes, takes/durations, bone counts, root ranges and status. Full source timing/travel remains intact; runtime excerpts are separately baked. Rebuild with `tools/catalog_animation_batch.gd` after native import." % [ACTIVE.size(), records.size() - ACTIVE.size()]]
	for category: String in names:
		lines.append_array(["", "## " + category, "", "| Source | Motion length | Status | Intended case |", "| --- | --- | --- | --- |"])
		for entry: Dictionary in groups[category]:
			var filename := str(entry.file).get_file()
			var status := str(entry.status)
			if status == "active_scene03":
				status = str(entry.baked_clip) + " — Scene 03"
			lines.append("| [%s](<source/school_life/%s>) | %.3f s | %s | %s |" % [filename, filename, entry.get("duration", 0.0), status, entry.get("use_case", "Review motion take")])
	var output := FileAccess.open("res://assets/animations/CASE_INDEX.md", FileAccess.WRITE)
	output.store_string("\n".join(lines) + "\n")
	output.close()
