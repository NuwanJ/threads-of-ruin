extends Node

# Loads video-generated frame sequences from assets/<anim>/ into Godot SpriteFrames
# alongside per-animation metadata (origin, frame_size, cycle_seconds, stride_heights).

var _cache: Dictionary = {}


func build_sprite_frames(anim_specs: Array[Dictionary], fallback_tex_path: String) -> Dictionary:
	# anim_specs: [{ "name": "idle", "folder": "corin_idle", "loop": true, "default_fps": 10.0 }]
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var meta: Dictionary = {}

	for spec in anim_specs:
		var anim_name: String = str(spec.get("name", "idle"))
		var folder: String = str(spec.get("folder", ""))
		var should_loop: bool = bool(spec.get("loop", true))
		var default_fps: float = float(spec.get("default_fps", 10.0))

		var info: Dictionary = _load_anim_folder(folder, default_fps, should_loop)
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, should_loop)

		if info.get("valid", false):
			sf.set_animation_speed(anim_name, float(info.get("fps", default_fps)))
			var frames: Array = info.get("frames", [])
			for tex in frames:
				sf.add_frame(anim_name, tex)
			meta[anim_name] = {
				"origin": info.get("origin", Vector2(0.5, 0.92)),
				"frame_size": info.get("frame_size", Vector2(128, 128)),
				"cycle_seconds": float(info.get("cycle_seconds", 0.7)),
				"stride_heights": float(info.get("stride_heights", 0.9)),
				"duration_seconds": float(info.get("duration_seconds", 0.5)),
			}
		else:
			sf.set_animation_speed(anim_name, default_fps)
			var fb_tex: Texture2D = load(fallback_tex_path)
			if fb_tex:
				sf.add_frame(anim_name, fb_tex)
				meta[anim_name] = {
					"origin": Vector2(0.5, 0.94),
					"frame_size": fb_tex.get_size(),
					"cycle_seconds": 0.7,
					"stride_heights": 0.9,
					"duration_seconds": 0.45,
				}
	return {
		"sprite_frames": sf,
		"meta": meta,
	}


func _load_anim_folder(folder: String, default_fps: float, should_loop: bool) -> Dictionary:
	if folder.is_empty():
		return {"valid": false}
	if _cache.has(folder):
		return _cache[folder]

	var base_dir := "res://assets/%s" % folder
	var anim_json_path := "%s/animation.json" % base_dir
	if not FileAccess.file_exists(anim_json_path):
		return {"valid": false}

	var f := FileAccess.open(anim_json_path, FileAccess.READ)
	if f == null:
		return {"valid": false}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"valid": false}

	var data: Dictionary = parsed
	var fps: float = default_fps
	var frame_count: int = 0
	var anims_arr: Variant = data.get("anims", [])
	if anims_arr is Array and not anims_arr.is_empty():
		var first_anim: Variant = anims_arr[0]
		if first_anim is Dictionary:
			fps = float(first_anim.get("frameRate", default_fps))
			var fr_list: Variant = first_anim.get("frames", [])
			if fr_list is Array:
				frame_count = fr_list.size()

	var frames: Array[Texture2D] = []
	var max_scan: int = frame_count if frame_count > 0 else 64
	for i in range(max_scan):
		var frame_path := "%s/frame_%03d.png" % [base_dir, i]
		if ResourceLoader.exists(frame_path):
			var tex: Texture2D = load(frame_path)
			if tex:
				frames.append(tex)
		elif frame_count == 0:
			break

	if frames.is_empty():
		return {"valid": false}

	var origin_vec := Vector2(0.5, 0.92)
	var orig_raw: Variant = data.get("origin", null)
	if orig_raw is Array and orig_raw.size() >= 2:
		origin_vec = Vector2(float(orig_raw[0]), float(orig_raw[1]))

	var tex_size := frames[0].get_size()
	var ts_raw: Variant = data.get("textureSize", null)
	if ts_raw is Array and ts_raw.size() >= 2:
		tex_size = Vector2(float(ts_raw[0]), float(ts_raw[1]))

	var cycle_s: float = float(data.get("cycleSeconds", float(frames.size()) / maxf(fps, 1.0)))
	var stride_h: float = float(data.get("strideHeights", 0.9))
	var dur_s: float = float(frames.size()) / maxf(fps, 1.0)

	var result: Dictionary = {
		"valid": true,
		"frames": frames,
		"fps": fps,
		"loop": should_loop,
		"origin": origin_vec,
		"frame_size": tex_size,
		"cycle_seconds": cycle_s,
		"stride_heights": stride_h,
		"duration_seconds": dur_s,
	}
	_cache[folder] = result
	return result


func apply_anim_offset(sprite: AnimatedSprite2D, meta: Dictionary, anim_name: String) -> void:
	if not meta.has(anim_name):
		return
	var entry: Dictionary = meta[anim_name]
	var orig: Vector2 = entry.get("origin", Vector2(0.5, 0.92))
	var fsize: Vector2 = entry.get("frame_size", Vector2(128, 128))
	sprite.centered = false
	sprite.offset = Vector2(-orig.x * fsize.x, -orig.y * fsize.y)
