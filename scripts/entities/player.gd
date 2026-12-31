extends CharacterBody2D

@export var move_speed: float = 215.0
@export var staff_reach: float = 96.0
@export var staff_half_arc_deg: float = 64.0
@export var staff_cooldown: float = 0.36

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var lantern_light: PointLight2D = $LanternLight
@onready var source_aura: Node2D = $SourceAura

var _anim_meta: Dictionary = {}
var _current_anim: String = ""
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _invuln_timer: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _aim_dir: Vector2 = Vector2.RIGHT
var _facing_left: bool = false
var _cast_face_timer: float = 0.0
var _dead: bool = false
var _effects_parent: Node2D = null
var _gaze_slowed: bool = false
var _last_status_key: String = ""


func _ready() -> void:
	add_to_group("player")
	_setup_animations()
	GameState.channelling_changed.connect(_on_channelling_changed)
	GameState.game_ended.connect(_on_game_ended)
	_play_anim("idle")


func set_effects_parent(node: Node2D) -> void:
	_effects_parent = node


func _setup_animations() -> void:
	var specs: Array[Dictionary] = [
		{"name": "idle", "folder": "corin_idle", "loop": true, "default_fps": 10.0},
		{"name": "run", "folder": "corin_run", "loop": true, "default_fps": 12.0},
		{"name": "attack", "folder": "corin_attack", "loop": false, "default_fps": 14.0},
		{"name": "death", "folder": "corin_death", "loop": false, "default_fps": 10.0},
	]
	var built: Dictionary = AnimLoader.build_sprite_frames(specs, "res://assets/sprites/corin_idle.png")
	sprite.sprite_frames = built["sprite_frames"]
	_anim_meta = built["meta"]
	sprite.scale = Vector2.ONE


func _play_anim(anim_name: String, force: bool = false) -> void:
	if _current_anim == anim_name and not force:
		return
	_current_anim = anim_name
	AnimLoader.apply_anim_offset(sprite, _anim_meta, anim_name)
	sprite.speed_scale = 1.0
	sprite.play(anim_name)


func _on_channelling_changed(active: bool) -> void:
	source_aura.visible = active
	if lantern_light:
		lantern_light.energy = 1.35 if active else 0.95


func _on_game_ended(won: bool, _reason: String) -> void:
	if not won and not _dead:
		_dead = true
		_play_anim("death", true)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_game_over or _dead:
		return

	if event.is_action_pressed("debug_taint"):
		GameState.add_taint(25.0)
		AudioManager.play_sfx("illusion_vanish", -2.0, 0.05)
		return

	if event.is_action_pressed("channel") and not event.is_echo():
		if not GameState.is_channelling and not GameState.can_channel():
			AudioManager.play_sfx("thread_select", -8.0, 0.25)
			get_viewport().set_input_as_handled()
			return
		GameState.set_channelling(not GameState.is_channelling)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("strike"):
		_try_staff_strike()
		return

	if GameState.is_channelling and GameState.can_channel():
		if event.is_action_pressed("thread_fire"):
			GameState.push_thread(GameState.ThreadType.FIRE)
			AudioManager.play_sfx("thread_select", -4.0, 0.04)
		elif event.is_action_pressed("thread_air"):
			GameState.push_thread(GameState.ThreadType.AIR)
			AudioManager.play_sfx("thread_select", -4.0, 0.12)
		elif event.is_action_pressed("thread_earth"):
			GameState.push_thread(GameState.ThreadType.EARTH)
			AudioManager.play_sfx("thread_select", -4.0, 0.02)
		elif event.is_action_pressed("cast_weave"):
			_try_cast_weave()


func _physics_process(delta: float) -> void:
	if GameState.is_game_over or _dead:
		velocity = Vector2.ZERO
		return

	# Ensure channelling turns off if silenced or inside the Ancient Grove
	if GameState.is_channelling and not GameState.can_channel():
		GameState.set_channelling(false)

	var is_channelling: bool = GameState.is_channelling
	if is_channelling:
		GameState.add_taint(GameState.TAINT_PER_SECOND * delta)
		source_aura.queue_redraw()

	# Check Duskblade eyeless gaze slow (40% slow at close range)
	_gaze_slowed = false
	for db in get_tree().get_nodes_in_group("duskblades"):
		if is_instance_valid(db) and db.is_inside_tree() and db.has_method("is_gazing_at"):
			if db.is_gazing_at(global_position):
				_gaze_slowed = true
				break

	_update_status_indicator()

	# Aim toward mouse (used for staff strike and weave targeting)
	var mouse_world: Vector2 = get_global_mouse_position()
	var to_mouse: Vector2 = mouse_world - global_position
	if to_mouse.length_squared() > 4.0:
		_aim_dir = to_mouse.normalized()

	# Movement input
	var move_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if move_vec.length_squared() > 1.0:
		move_vec = move_vec.normalized()

	var current_speed: float = move_speed * (0.86 if is_channelling else 1.0)
	if _gaze_slowed:
		current_speed *= 0.60
	velocity = move_vec * current_speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 820.0 * delta)
	move_and_slide()

	# Timers
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _cast_face_timer > 0.0:
		_cast_face_timer = maxf(0.0, _cast_face_timer - delta)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		sprite.modulate.a = 0.55 if int(_invuln_timer * 18.0) % 2 == 0 else 1.0
	else:
		sprite.modulate.a = 1.0

	# Subtle icy-pale tint when slowed by Duskblade gaze
	if _gaze_slowed:
		sprite.modulate.r = 0.78
		sprite.modulate.g = 0.84
		sprite.modulate.b = 1.0
	else:
		sprite.modulate.r = 1.0
		sprite.modulate.g = 1.0
		sprite.modulate.b = 1.0

	# Face movement direction unless mid-strike or mid-cast
	if _attack_timer <= 0.0 and _cast_face_timer <= 0.0 and absf(move_vec.x) > 0.05:
		_facing_left = move_vec.x < 0.0
	sprite.flip_h = _facing_left

	# Animation state
	if _attack_timer > 0.0:
		pass
	elif move_vec.length_squared() > 0.04:
		_play_anim("run")
		var run_meta: Dictionary = _anim_meta.get("run", {})
		var cyc: float = float(run_meta.get("cycle_seconds", 0.65))
		var stride_h: float = float(run_meta.get("stride_heights", 1.6))
		var rate: float = clampf((velocity.length() * cyc) / maxf(stride_h * 96.0, 1.0), 0.6, 1.8)
		sprite.speed_scale = rate
	else:
		_play_anim("idle")


func _update_status_indicator() -> void:
	var txt: String = ""
	var col: Color = Color(0.85, 0.88, 0.96, 1.0)
	if GameState.in_ancient_grove:
		txt = "ANCIENT GROVE — THE SOURCE IS SILENT"
		col = Color(0.68, 0.92, 0.76, 1.0)
	elif GameState.source_silenced_timer > 0.0:
		txt = "SHIELDED FROM THE SOURCE (%.1fs)" % GameState.source_silenced_timer
		col = Color(0.95, 0.42, 0.46, 1.0)
	elif _gaze_slowed:
		txt = "DUSKBLADE GAZE — SLOWED (-40%)"
		col = Color(0.76, 0.78, 0.98, 1.0)

	if txt != _last_status_key:
		_last_status_key = txt
		GameState.update_status(txt, col)


func _try_staff_strike() -> void:
	if _attack_cooldown_timer > 0.0:
		return
	_attack_cooldown_timer = staff_cooldown
	var atk_meta: Dictionary = _anim_meta.get("attack", {})
	_attack_timer = minf(float(atk_meta.get("duration_seconds", 0.36)), 0.38)
	if absf(_aim_dir.x) > 0.05:
		_facing_left = _aim_dir.x < 0.0
		sprite.flip_h = _facing_left
	_play_anim("attack", true)
	AudioManager.play_sfx("staff_swing", -2.5, 0.1)

	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	WeaveEffects.spawn_staff_arc(parent_node, global_position + Vector2(0, -18), _aim_dir, staff_reach, deg_to_rad(staff_half_arc_deg))

	var hit_any: bool = false
	var cos_limit: float = cos(deg_to_rad(staff_half_arc_deg))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.is_inside_tree():
			continue
		var diff: Vector2 = enemy.global_position - global_position
		var dist: float = diff.length()
		if dist <= staff_reach + 24.0:
			var dir_to: Vector2 = diff.normalized() if dist > 0.01 else _aim_dir
			if dir_to.dot(_aim_dir) >= cos_limit or dist < 34.0:
				if enemy.has_method("take_damage"):
					enemy.take_damage(1, _aim_dir * 220.0, true)
					hit_any = true

	# Paranoia stakes at 75+ Taint: disguised villagers can be struck if Corin swings at them
	for villager in get_tree().get_nodes_in_group("villagers"):
		if not is_instance_valid(villager) or not villager.is_inside_tree():
			continue
		if villager.has_method("is_hallucinated") and villager.is_hallucinated():
			var diff: Vector2 = villager.global_position - global_position
			var dist: float = diff.length()
			if dist <= staff_reach + 16.0:
				var dir_to: Vector2 = diff.normalized() if dist > 0.01 else _aim_dir
				if dir_to.dot(_aim_dir) >= cos_limit or dist < 30.0:
					villager.take_damage(1)
					hit_any = true

	if hit_any:
		AudioManager.play_sfx("staff_hit", -1.5, 0.1)
		GameState.request_shake(4.5, 0.12)


func _try_cast_weave() -> void:
	if not GameState.can_channel() or GameState.selected_threads.size() < 2:
		return
	var threads: Array[int] = GameState.consume_threads()
	var weave_id: String = GameState.get_weave_id(threads[0], threads[1])
	if weave_id.is_empty():
		return

	if absf(_aim_dir.x) > 0.05:
		_facing_left = _aim_dir.x < 0.0
		sprite.flip_h = _facing_left
	_cast_face_timer = 0.22

	GameState.weaves_cast += 1
	GameState.add_taint(GameState.TAINT_PER_WEAVE)
	if GameState.is_game_over:
		return

	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	var cursor_pos: Vector2 = get_global_mouse_position()
	var cast_origin: Vector2 = global_position + Vector2(0, -18) + _aim_dir * 24.0

	match weave_id:
		"fireball":
			WeaveEffects.spawn_fireball(parent_node, cast_origin, _aim_dir)
		"gust":
			WeaveEffects.spawn_gust(parent_node, global_position + Vector2(0, -16), _aim_dir)
		"eruption":
			WeaveEffects.spawn_eruption(parent_node, global_position)
		"lightning":
			WeaveEffects.spawn_lightning(parent_node, cursor_pos)
		"burning_ground":
			WeaveEffects.spawn_burning_ground(parent_node, cursor_pos)
		"stone_barrier":
			WeaveEffects.spawn_stone_barrier(parent_node, cursor_pos, _aim_dir)


func take_damage(amount: int, knockback_vec: Vector2 = Vector2.ZERO, glancing: bool = false) -> void:
	if _dead or _invuln_timer > 0.0 or GameState.is_game_over:
		return
	_invuln_timer = 0.65
	_knockback = knockback_vec
	AudioManager.play_sfx("player_hurt", -1.5, 0.08)
	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	WeaveEffects.spawn_damage_number(parent_node, global_position + Vector2(0, -64), amount, glancing)
	GameState.damage_player(amount)
	if GameState.player_health <= 0:
		_dead = true
		_play_anim("death", true)
