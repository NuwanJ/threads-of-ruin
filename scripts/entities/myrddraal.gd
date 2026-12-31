extends CharacterBody2D

signal died(enemy: Node2D)

@export var max_hp: int = 8
@export var move_speed: float = 112.0
@export var attack_damage: int = 38
@export var min_attack_damage: int = 23
@export var attack_range: float = 88.0
@export var windup_duration: float = 0.48
@export var recover_duration: float = 0.58
@export var gaze_range: float = 210.0
@export var teleport_cooldown: float = 4.2
@export var aggro_radius: float = 430.0

enum State { IDLE, CHASE, WINDUP, STRIKE, RECOVER, TELEPORT_OUT, TELEPORT_IN, DEAD }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var telegraph: Node2D = $WindupTelegraph
@onready var link_drawer: Node2D = $LinkDrawer

var hp: int = 8
var pack_id: int = -1
var is_alerted: bool = false
var linked_pack: Array[Node2D] = []
var respect_stedding_boundary: bool = false
var stedding_min_x: float = 700.0

var _state: State = State.IDLE
var _state_timer: float = 0.0
var _teleport_timer: float = 2.6
var _teleport_dest: Vector2 = Vector2.ZERO
var _anim_meta: Dictionary = {}
var _current_anim: String = ""
var _knockback: Vector2 = Vector2.ZERO
var _shader_mat: ShaderMaterial = null
var _outline_target: float = 0.0
var _outline_current: float = 0.0
var _flash_amount: float = 0.0
var _strike_dir: Vector2 = Vector2.RIGHT
var _effects_parent: Node2D = null
var _gaze_active: bool = false


func _ready() -> void:
	hp = max_hp
	move_speed *= GameState.get_enemy_speed_multiplier()
	windup_duration = maxf(0.26, windup_duration * GameState.get_enemy_windup_multiplier())
	teleport_cooldown = maxf(2.6, teleport_cooldown * GameState.get_enemy_windup_multiplier())
	add_to_group("enemies")
	add_to_group("myrddraal")
	_setup_animations()
	_setup_shader()
	telegraph.visible = false
	GameState.channelling_changed.connect(_on_channelling_changed)
	_outline_target = 1.0 if GameState.is_channelling else 0.0
	_outline_current = _outline_target
	_update_shader()
	_play_anim("idle")


func configure_pack(p_pack_id: int, pack_members: Array[Node2D], effects_parent: Node2D, start_alerted: bool = false) -> void:
	pack_id = p_pack_id
	linked_pack = pack_members.duplicate()
	_effects_parent = effects_parent
	is_alerted = start_alerted
	if is_alerted and _state == State.IDLE:
		_state = State.CHASE


func set_stedding_boundary(min_x: float) -> void:
	respect_stedding_boundary = true
	stedding_min_x = min_x


func is_alive() -> bool:
	return _state != State.DEAD


func is_gazing_at(pos: Vector2) -> bool:
	if _state == State.DEAD or _state == State.TELEPORT_OUT or _state == State.TELEPORT_IN:
		return false
	if respect_stedding_boundary and pos.x >= stedding_min_x:
		return false
	return global_position.distance_to(pos) <= gaze_range


func alert_pack() -> void:
	if is_alerted:
		return
	is_alerted = true
	if _state == State.IDLE:
		_state = State.CHASE
	for member in linked_pack:
		if is_instance_valid(member) and member.is_inside_tree() and member.has_method("alert_pack"):
			member.alert_pack()


func _setup_animations() -> void:
	var specs: Array[Dictionary] = [
		{"name": "idle", "folder": "myrddraal_idle", "loop": true, "default_fps": 10.0},
		{"name": "walk", "folder": "myrddraal_walk", "loop": true, "default_fps": 10.0},
		{"name": "attack", "folder": "myrddraal_attack", "loop": false, "default_fps": 12.0},
		{"name": "death", "folder": "myrddraal_death", "loop": false, "default_fps": 10.0},
	]
	var built: Dictionary = AnimLoader.build_sprite_frames(specs, "res://assets/sprites/myrddraal_idle.png")
	sprite.sprite_frames = built["sprite_frames"]
	_anim_meta = built["meta"]
	sprite.scale = Vector2.ONE


func _setup_shader() -> void:
	var sh: Shader = load("res://assets/shaders/enemy_outline.gdshader")
	if sh:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh
		sprite.material = _shader_mat


func _on_channelling_changed(active: bool) -> void:
	_outline_target = 1.0 if active else 0.0
	if link_drawer:
		link_drawer.queue_redraw()


func _update_shader() -> void:
	if _shader_mat:
		_shader_mat.set_shader_parameter("outline_strength", _outline_current)
		_shader_mat.set_shader_parameter("flash_amount", _flash_amount)


func _play_anim(anim_name: String, force: bool = false) -> void:
	if _current_anim == anim_name and not force:
		return
	_current_anim = anim_name
	AnimLoader.apply_anim_offset(sprite, _anim_meta, anim_name)
	sprite.speed_scale = 1.0
	sprite.play(anim_name)


func _is_in_fire_light() -> bool:
	for zone in get_tree().get_nodes_in_group("fire_light_zones"):
		if is_instance_valid(zone) and zone.is_inside_tree() and zone.has_method("contains_point"):
			if zone.contains_point(global_position, 12.0):
				return true
	return false


func _find_shadow_teleport_target(player_pos: Vector2) -> Variant:
	if _is_in_fire_light():
		return null
	var best_pos: Variant = null
	var best_score: float = INF
	for patch in get_tree().get_nodes_in_group("shadow_patches"):
		if not is_instance_valid(patch) or not patch.is_inside_tree():
			continue
		if not patch.has_method("is_available_for_teleport") or not patch.is_available_for_teleport():
			continue
		var ppos: Vector2 = patch.global_position
		if respect_stedding_boundary and ppos.x >= stedding_min_x - 36.0:
			continue
		var dist_self: float = global_position.distance_to(ppos)
		if dist_self < 130.0 or dist_self > 680.0:
			continue
		var dist_player: float = ppos.distance_to(player_pos)
		if dist_player < 65.0 or dist_player > 420.0:
			continue
		# Prefer shadow patches that flank close to Rand
		var score: float = absf(dist_player - 150.0)
		if score < best_score:
			best_score = score
			best_pos = ppos
	return best_pos


func _physics_process(delta: float) -> void:
	_outline_current = lerpf(_outline_current, _outline_target, clampf(delta * 12.0, 0.0, 1.0))
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - delta * 4.5)
	_update_shader()

	if link_drawer:
		link_drawer.queue_redraw()

	if _state == State.DEAD or GameState.is_game_over:
		velocity = Vector2.ZERO
		return

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	_gaze_active = is_instance_valid(player) and is_gazing_at(player.global_position)

	if _teleport_timer > 0.0:
		_teleport_timer = maxf(0.0, _teleport_timer - delta)

	match _state:
		State.IDLE:
			telegraph.visible = false
			velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			_play_anim("idle")
			if is_instance_valid(player) and global_position.distance_to(player.global_position) <= aggro_radius:
				alert_pack()

		State.CHASE:
			telegraph.visible = false
			if is_instance_valid(player):
				var ppos: Vector2 = player.global_position
				var target_pos: Vector2 = ppos
				if respect_stedding_boundary and target_pos.x >= stedding_min_x:
					target_pos.x = stedding_min_x - 32.0
				var real_dist: float = global_position.distance_to(ppos)

				# Shadow teleport when off cooldown and not illuminated by a Fire weave
				if _teleport_timer <= 0.0 and real_dist > 140.0 and real_dist < 640.0:
					var dest: Variant = _find_shadow_teleport_target(ppos)
					if dest != null:
						_begin_teleport(dest as Vector2)
						return

				if real_dist <= attack_range and (not respect_stedding_boundary or ppos.x < stedding_min_x):
					_begin_windup((ppos - global_position).normalized())
				else:
					var diff: Vector2 = target_pos - global_position
					if diff.length() > 16.0:
						var dir: Vector2 = diff.normalized()
						if absf(dir.x) > 0.05:
							sprite.flip_h = dir.x < 0.0
						velocity = dir * move_speed + _knockback
						_play_anim("walk")
						var walk_meta: Dictionary = _anim_meta.get("walk", {})
						var cyc: float = float(walk_meta.get("cycle_seconds", 0.85))
						var stride_h: float = float(walk_meta.get("stride_heights", 0.9))
						sprite.speed_scale = clampf((move_speed * cyc) / maxf(stride_h * 114.0, 1.0), 0.7, 1.6)
					else:
						velocity = _knockback
						_play_anim("idle")
			else:
				velocity = _knockback
				_play_anim("idle")
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if respect_stedding_boundary and global_position.x > stedding_min_x - 20.0:
				global_position.x = stedding_min_x - 20.0

		State.TELEPORT_OUT:
			_state_timer -= delta
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				global_position = _teleport_dest
				var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
				WeaveEffects.spawn_shadow_burst(parent_node, global_position + Vector2(0, -34))
				AudioManager.play_sfx("shadow_step", -2.5, 0.08)
				_state = State.TELEPORT_IN
				_state_timer = 0.28
				sprite.visible = true
				shadow.visible = true
				sprite.modulate.a = 0.35

		State.TELEPORT_IN:
			_state_timer -= delta
			velocity = Vector2.ZERO
			var frac: float = 1.0 - clampf(_state_timer / 0.28, 0.0, 1.0)
			sprite.modulate.a = lerpf(0.35, 1.0, frac)
			if _state_timer <= 0.0:
				sprite.modulate.a = 1.0
				collision_layer = 8
				_teleport_timer = teleport_cooldown
				_state = State.CHASE

		State.WINDUP:
			_state_timer -= delta
			velocity = _knockback * 0.35
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			var progress: float = clampf(1.0 - (_state_timer / maxf(windup_duration, 0.01)), 0.0, 1.0)
			telegraph.set("progress", progress)
			telegraph.set("aim_dir", _strike_dir)
			telegraph.visible = true
			telegraph.queue_redraw()
			if _state_timer <= 0.0:
				_execute_strike()

		State.STRIKE:
			_state_timer -= delta
			telegraph.visible = false
			velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = recover_duration
				_play_anim("idle")

		State.RECOVER:
			_state_timer -= delta
			velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if _state_timer <= 0.0:
				_state = State.CHASE


func _begin_teleport(dest: Vector2) -> void:
	_state = State.TELEPORT_OUT
	_state_timer = 0.26
	_teleport_dest = dest
	telegraph.visible = false
	collision_layer = 0
	sprite.visible = false
	shadow.visible = false
	AudioManager.play_sfx("shadow_step", -2.5, 0.08)
	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	WeaveEffects.spawn_shadow_burst(parent_node, global_position + Vector2(0, -34))


func _begin_windup(dir: Vector2) -> void:
	_state = State.WINDUP
	_state_timer = windup_duration
	_strike_dir = dir if dir.length_squared() > 0.01 else Vector2.RIGHT
	if absf(_strike_dir.x) > 0.05:
		sprite.flip_h = _strike_dir.x < 0.0
	_play_anim("attack", true)
	sprite.speed_scale = 0.9
	telegraph.visible = true


func _execute_strike() -> void:
	_state = State.STRIKE
	_state_timer = 0.22
	telegraph.visible = false
	AudioManager.play_sfx("enemy_attack", -1.5, 0.08)
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player) and player.is_inside_tree():
		var diff: Vector2 = player.global_position - global_position
		var dist: float = diff.length()
		var max_reach: float = attack_range + 30.0
		if dist <= max_reach and player.has_method("take_damage"):
			var dir_to: Vector2 = diff.normalized() if dist > 0.01 else _strike_dir
			var alignment: float = dir_to.dot(_strike_dir)
			# If Rand slipped behind the Myrddraal beyond close body range, avoid the strike
			if alignment < 0.15 and dist > 54.0:
				return
			# Distance falloff: 100% at point-blank (<=34px), scaling down to min_attack_damage at max_reach
			var dist_t: float = clampf((dist - 34.0) / maxf(max_reach - 34.0, 1.0), 0.0, 1.0)
			var raw_dmg: float = lerpf(float(attack_damage), float(min_attack_damage), dist_t)
			# Angle multiplier: direct front full hit, glancing reduction on flanks/back
			var angle_mult: float = 1.0
			var is_glancing: bool = false
			if alignment < 0.70:
				is_glancing = true
				if alignment >= 0.15:
					var side_t: float = clampf((alignment - 0.15) / 0.55, 0.0, 1.0)
					angle_mult = lerpf(0.70, 1.0, side_t)
				else:
					angle_mult = 0.58
			var final_dmg: int = maxi(1, int(round(raw_dmg * angle_mult * GameState.get_enemy_damage_multiplier())))
			var knock_dir: Vector2 = dir_to if dist > 0.01 else _strike_dir
			player.take_damage(final_dmg, knock_dir * (230.0 if is_glancing else 300.0), is_glancing)


func apply_knockback(impulse: Vector2) -> void:
	if _state == State.DEAD or _state == State.TELEPORT_OUT:
		return
	alert_pack()
	_knockback = impulse * 0.72
	if _state == State.WINDUP:
		_state = State.RECOVER
		_state_timer = 0.3
		telegraph.visible = false


func take_damage(amount: int, knockback_vec: Vector2 = Vector2.ZERO, _aggro_player: bool = true) -> void:
	if _state == State.DEAD or _state == State.TELEPORT_OUT:
		return
	alert_pack()
	hp -= amount
	_flash_amount = 1.0
	if knockback_vec.length_squared() > 1.0:
		_knockback = knockback_vec * 0.65
	if hp <= 0:
		_die()
	else:
		AudioManager.play_sfx("enemy_hit", -2.5, 0.08)


func _die() -> void:
	_state = State.DEAD
	telegraph.visible = false
	collision_layer = 0
	collision_mask = 0
	sprite.visible = true
	sprite.modulate.a = 1.0
	GameState.enemies_slain += 1
	AudioManager.play_sfx("link_sever", -1.0, 0.05)
	GameState.request_shake(8.5, 0.28)
	_play_anim("death", true)

	# Sever pack link: every linked Trolloc dies immediately!
	var linked_killed: int = 0
	for member in linked_pack:
		if is_instance_valid(member) and member.is_inside_tree() and member.has_method("is_alive") and member.is_alive():
			if member.has_method("die_from_link"):
				member.die_from_link()
				linked_killed += 1
	if linked_killed > 0:
		GameState.show_banner("Myrddraal Slain!", "The dark tether snaps — %d linked Trollocs fall!" % linked_killed, 2.8)

	died.emit(self)
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)
