extends CharacterBody2D

signal died(enemy: Node2D, was_illusion: bool)

@export var max_hp: int = 3
@export var move_speed: float = 72.0
@export var attack_damage: int = 20
@export var min_attack_damage: int = 12
@export var villager_damage: int = 1
@export var attack_range: float = 78.0
@export var windup_duration: float = 0.5
@export var recover_duration: float = 0.65
@export var aggro_radius: float = 340.0

enum State { CHASE, WINDUP, STRIKE, RECOVER, DEAD }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow
@onready var telegraph: Node2D = $WindupTelegraph

var hp: int = 3
var is_false_illusion: bool = false
var patrol_points: Array[Vector2] = []
var patrol_index: int = 0
var pack_id: int = -1
var is_alerted: bool = true
var respect_stedding_boundary: bool = false
var stedding_min_x: float = 700.0

var _state: State = State.CHASE
var _state_timer: float = 0.0
var _anim_meta: Dictionary = {}
var _current_anim: String = ""
var _knockback: Vector2 = Vector2.ZERO
var _shader_mat: ShaderMaterial = null
var _outline_target: float = 0.0
var _outline_current: float = 0.0
var _flash_amount: float = 0.0
var _aggro_player_timer: float = 0.0
var _strike_dir: Vector2 = Vector2.RIGHT
var _target_node: Node2D = null
var _effects_parent: Node2D = null


func _ready() -> void:
	hp = max_hp
	move_speed *= GameState.get_enemy_speed_multiplier()
	windup_duration = maxf(0.26, windup_duration * GameState.get_enemy_windup_multiplier())
	add_to_group("enemies")
	_setup_animations()
	_setup_shader()
	shadow.visible = not is_false_illusion
	telegraph.visible = false
	GameState.channelling_changed.connect(_on_channelling_changed)
	_outline_target = 1.0 if GameState.is_channelling else 0.0
	_outline_current = _outline_target
	_update_shader()
	_play_anim("walk")


func configure(illusion: bool, effects_parent: Node2D) -> void:
	is_false_illusion = illusion
	_effects_parent = effects_parent
	if is_inside_tree() and shadow:
		shadow.visible = not is_false_illusion


func configure_patrol(points: Array[Vector2], p_pack_id: int, effects_parent: Node2D) -> void:
	patrol_points = points.duplicate()
	patrol_index = 0
	pack_id = p_pack_id
	is_alerted = patrol_points.is_empty()
	_effects_parent = effects_parent


func set_stedding_boundary(min_x: float) -> void:
	respect_stedding_boundary = true
	stedding_min_x = min_x


func is_alive() -> bool:
	return _state != State.DEAD


func alert_pack() -> void:
	if is_alerted:
		return
	is_alerted = true
	if pack_id < 0 or not is_inside_tree():
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e != self and e.is_inside_tree():
			if "pack_id" in e and e.pack_id == pack_id and e.has_method("alert_pack"):
				e.alert_pack()


func _setup_animations() -> void:
	var specs: Array[Dictionary] = [
		{"name": "walk", "folder": "trolloc_walk", "loop": true, "default_fps": 10.0},
		{"name": "attack", "folder": "trolloc_attack", "loop": false, "default_fps": 12.0},
		{"name": "death", "folder": "trolloc_death", "loop": false, "default_fps": 10.0},
	]
	var built: Dictionary = AnimLoader.build_sprite_frames(specs, "res://assets/sprites/trolloc_idle.png")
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


func _physics_process(delta: float) -> void:
	_outline_current = lerpf(_outline_current, _outline_target, clampf(delta * 12.0, 0.0, 1.0))
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - delta * 4.5)
	_update_shader()

	if _state == State.DEAD or GameState.is_game_over:
		velocity = Vector2.ZERO
		return

	if _aggro_player_timer > 0.0:
		_aggro_player_timer = maxf(0.0, _aggro_player_timer - delta)

	# Patrol mode for Level 2 packs until player approaches or pack is alerted
	if not is_alerted and not patrol_points.is_empty():
		var player_node: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(player_node) and global_position.distance_to(player_node.global_position) <= aggro_radius:
			alert_pack()
		else:
			_process_patrol(delta)
			return

	_target_node = _pick_target()

	match _state:
		State.CHASE:
			telegraph.visible = false
			if is_instance_valid(_target_node):
				var target_pos: Vector2 = _target_node.global_position
				if respect_stedding_boundary and target_pos.x >= stedding_min_x:
					# Refuse to enter the Stedding; pace at the edge
					target_pos.x = stedding_min_x - 28.0
				var diff: Vector2 = target_pos - global_position
				var dist: float = diff.length()
				var real_dist: float = global_position.distance_to(_target_node.global_position)
				if real_dist <= attack_range and (not respect_stedding_boundary or _target_node.global_position.x < stedding_min_x):
					_begin_windup((_target_node.global_position - global_position).normalized())
				elif dist > 16.0:
					var dir: Vector2 = diff.normalized()
					if absf(dir.x) > 0.05:
						sprite.flip_h = dir.x < 0.0
					velocity = dir * move_speed + _knockback
					_play_anim("walk")
					var walk_meta: Dictionary = _anim_meta.get("walk", {})
					var cyc: float = float(walk_meta.get("cycle_seconds", 0.9))
					var stride_h: float = float(walk_meta.get("stride_heights", 0.85))
					sprite.speed_scale = clampf((move_speed * cyc) / maxf(stride_h * 124.0, 1.0), 0.65, 1.6)
				else:
					velocity = _knockback
					sprite.speed_scale = 0.4
			else:
				velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if respect_stedding_boundary and global_position.x > stedding_min_x - 16.0:
				global_position.x = stedding_min_x - 16.0

		State.WINDUP:
			_state_timer -= delta
			velocity = _knockback * 0.4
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
				_play_anim("walk")

		State.RECOVER:
			_state_timer -= delta
			velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if _state_timer <= 0.0:
				_state = State.CHASE


func _process_patrol(delta: float) -> void:
	telegraph.visible = false
	var wp: Vector2 = patrol_points[patrol_index]
	var diff: Vector2 = wp - global_position
	if diff.length() <= 24.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		wp = patrol_points[patrol_index]
		diff = wp - global_position
	var dir: Vector2 = diff.normalized() if diff.length_squared() > 1.0 else Vector2.RIGHT
	if absf(dir.x) > 0.05:
		sprite.flip_h = dir.x < 0.0
	var p_speed: float = move_speed * 0.72
	velocity = dir * p_speed + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
	_play_anim("walk")
	sprite.speed_scale = 0.75
	move_and_slide()


func _pick_target() -> Node2D:
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if is_false_illusion:
		return player

	var best_villager: Node2D = null
	var best_v_dist: float = INF
	for v in get_tree().get_nodes_in_group("villagers"):
		if is_instance_valid(v) and v.is_inside_tree() and v.has_method("is_alive") and v.is_alive():
			var d: float = global_position.distance_to(v.global_position)
			if d < best_v_dist:
				best_v_dist = d
				best_villager = v as Node2D

	if is_instance_valid(player):
		var p_dist: float = global_position.distance_to(player.global_position)
		if _aggro_player_timer > 0.0 or p_dist < 280.0 or best_villager == null:
			return player
		if p_dist < best_v_dist * 0.85:
			return player

	return best_villager if best_villager != null else player


func _begin_windup(dir: Vector2) -> void:
	_state = State.WINDUP
	_state_timer = windup_duration
	_strike_dir = dir if dir.length_squared() > 0.01 else Vector2.RIGHT
	if absf(_strike_dir.x) > 0.05:
		sprite.flip_h = _strike_dir.x < 0.0
	_play_anim("attack", true)
	sprite.speed_scale = 0.85
	telegraph.visible = true


func _execute_strike() -> void:
	_state = State.STRIKE
	_state_timer = 0.22
	telegraph.visible = false

	if is_false_illusion:
		_vanish_illusion()
		return

	AudioManager.play_sfx("enemy_attack", -3.0, 0.1)
	if is_instance_valid(_target_node) and _target_node.is_inside_tree():
		var diff: Vector2 = _target_node.global_position - global_position
		var dist: float = diff.length()
		var max_reach: float = attack_range + 28.0
		if dist <= max_reach and _target_node.has_method("take_damage"):
			if _target_node.is_in_group("player"):
				var dir_to: Vector2 = diff.normalized() if dist > 0.01 else _strike_dir
				var alignment: float = dir_to.dot(_strike_dir)
				# If Rand sidestepped completely behind the swing beyond body-clip range, it misses
				if alignment < 0.15 and dist > 52.0:
					return
				# Distance falloff: 100% at point-blank (<=32px), scaling down to min_attack_damage at max_reach
				var dist_t: float = clampf((dist - 32.0) / maxf(max_reach - 32.0, 1.0), 0.0, 1.0)
				var raw_dmg: float = lerpf(float(attack_damage), float(min_attack_damage), dist_t)
				# Angle multiplier: full hit in direct front (>=0.70), glancing reduction on flanks/back
				var angle_mult: float = 1.0
				var is_glancing: bool = false
				if alignment < 0.70:
					is_glancing = true
					if alignment >= 0.15:
						var side_t: float = clampf((alignment - 0.15) / 0.55, 0.0, 1.0)
						angle_mult = lerpf(0.72, 1.0, side_t)
					else:
						angle_mult = 0.62
				var final_dmg: int = maxi(1, int(round(raw_dmg * angle_mult * GameState.get_enemy_damage_multiplier())))
				var knock_dir: Vector2 = dir_to if dist > 0.01 else _strike_dir
				_target_node.take_damage(final_dmg, knock_dir * (200.0 if is_glancing else 260.0), is_glancing)
			else:
				_target_node.take_damage(villager_damage)


func apply_knockback(impulse: Vector2) -> void:
	if _state == State.DEAD:
		return
	if is_false_illusion:
		_vanish_illusion()
		return
	alert_pack()
	_knockback = impulse
	if _state == State.WINDUP:
		_state = State.RECOVER
		_state_timer = 0.35
		telegraph.visible = false


func take_damage(amount: int, knockback_vec: Vector2 = Vector2.ZERO, aggro_player: bool = true) -> void:
	if _state == State.DEAD:
		return
	if is_false_illusion:
		_vanish_illusion()
		return

	alert_pack()
	hp -= amount
	_flash_amount = 1.0
	if knockback_vec.length_squared() > 1.0:
		_knockback = knockback_vec
	if aggro_player:
		_aggro_player_timer = 5.0

	if hp <= 0:
		_die()
	else:
		AudioManager.play_sfx("enemy_hit", -3.0, 0.1)


func die_from_link() -> void:
	if _state == State.DEAD:
		return
	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	WeaveEffects.spawn_link_sever_burst(parent_node, global_position + Vector2(0, -34))
	_die()


func _vanish_illusion() -> void:
	if _state == State.DEAD:
		return
	_state = State.DEAD
	telegraph.visible = false
	AudioManager.play_sfx("illusion_vanish", -2.5, 0.12)
	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	WeaveEffects.spawn_illusion_poof(parent_node, global_position + Vector2(0, -40))
	died.emit(self, true)
	queue_free()


func _die() -> void:
	_state = State.DEAD
	telegraph.visible = false
	collision_layer = 0
	collision_mask = 0
	GameState.enemies_slain += 1
	AudioManager.play_sfx("enemy_death", -2.0, 0.1)
	_play_anim("death", true)
	died.emit(self, false)
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(self, "modulate:a", 0.0, 0.55)
	tw.tween_callback(queue_free)
