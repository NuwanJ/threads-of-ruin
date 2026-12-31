extends CharacterBody2D

signal retreated(red_sister: Node2D)

@export var max_hp: int = 10
@export var move_speed: float = 104.0
@export var cast_range: float = 560.0
@export var preferred_dist: float = 310.0
@export var cast_cooldown: float = 4.6
@export var warn_duration: float = 1.0

enum State { STALK, WARNING, CASTING, RECOVER, RETREATING }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow

var hp: int = 10
var stedding_min_x: float = 700.0

var _state: State = State.STALK
var _state_timer: float = 0.0
var _cast_cd_timer: float = 2.8
var _anim_meta: Dictionary = {}
var _current_anim: String = ""
var _knockback: Vector2 = Vector2.ZERO
var _shader_mat: ShaderMaterial = null
var _outline_target: float = 0.0
var _outline_current: float = 0.0
var _flash_amount: float = 0.0
var _effects_parent: Node2D = null
var _retreat_dir: Vector2 = Vector2.LEFT


func _ready() -> void:
	hp = max_hp
	move_speed *= GameState.get_enemy_speed_multiplier()
	cast_cooldown = maxf(2.8, cast_cooldown * GameState.get_red_sister_cooldown_multiplier())
	warn_duration = maxf(0.75, warn_duration * GameState.get_red_sister_warn_multiplier())
	add_to_group("enemies")
	add_to_group("red_sisters")
	_setup_animations()
	_setup_shader()
	GameState.channelling_changed.connect(_on_channelling_changed)
	_outline_target = 1.0 if GameState.is_channelling else 0.0
	_outline_current = _outline_target
	_update_shader()
	_play_anim("idle")


func configure(effects_parent: Node2D, p_stedding_min_x: float = 700.0) -> void:
	_effects_parent = effects_parent
	stedding_min_x = p_stedding_min_x


func is_active() -> bool:
	return _state != State.RETREATING


func _setup_animations() -> void:
	var specs: Array[Dictionary] = [
		{"name": "idle", "folder": "red_sister_idle", "loop": true, "default_fps": 10.0},
		{"name": "walk", "folder": "red_sister_walk", "loop": true, "default_fps": 10.0},
		{"name": "cast", "folder": "red_sister_cast", "loop": false, "default_fps": 12.0},
	]
	var built: Dictionary = AnimLoader.build_sprite_frames(specs, "res://assets/sprites/red_sister_idle.png")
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


func _has_line_of_sight(target_pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var from_pt: Vector2 = global_position + Vector2(0, -18)
	var to_pt: Vector2 = target_pos + Vector2(0, -18)
	var query := PhysicsRayQueryParameters2D.create(from_pt, to_pt, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	return hit.is_empty()


func _physics_process(delta: float) -> void:
	_outline_current = lerpf(_outline_current, _outline_target, clampf(delta * 12.0, 0.0, 1.0))
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - delta * 4.5)
	_update_shader()

	if _state == State.RETREATING:
		velocity = _retreat_dir * (move_speed * 1.45)
		move_and_slide()
		return

	if GameState.is_game_over:
		velocity = Vector2.ZERO
		return

	if _cast_cd_timer > 0.0:
		_cast_cd_timer = maxf(0.0, _cast_cd_timer - delta)

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		velocity = Vector2.ZERO
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	if absf(to_player.x) > 4.0:
		sprite.flip_h = to_player.x < 0.0

	match _state:
		State.STALK:
			# Begin 1.0s invisible weave warning when in range with clear line-of-sight
			if _cast_cd_timer <= 0.0 and dist <= cast_range and not GameState.in_stedding and _has_line_of_sight(player.global_position):
				_begin_warning()
				return

			var move_dir := Vector2.ZERO
			if dist > preferred_dist + 50.0:
				move_dir = to_player.normalized()
			elif dist < preferred_dist - 85.0:
				move_dir = -to_player.normalized()
			else:
				# Strafe slightly to seek line of sight around ruins
				move_dir = Vector2(-to_player.y, to_player.x).normalized() * 0.55

			velocity = move_dir * move_speed + _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if global_position.x > stedding_min_x - 24.0:
				global_position.x = stedding_min_x - 24.0

			if velocity.length() > 14.0:
				_play_anim("walk")
				sprite.speed_scale = 0.95
			else:
				_play_anim("idle")

		State.WARNING:
			# 1.0s invisible warning — player feels screen shiver & chilling sound; NO visible weave!
			_state_timer -= delta
			velocity = _knockback * 0.3
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			_play_anim("idle")
			if _state_timer <= 0.0:
				_execute_invisible_weave(player)

		State.CASTING:
			_state_timer -= delta
			velocity = _knockback * 0.4
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = 0.45
				_play_anim("idle")

		State.RECOVER:
			_state_timer -= delta
			velocity = _knockback
			_knockback = _knockback.move_toward(Vector2.ZERO, 650.0 * delta)
			move_and_slide()
			if _state_timer <= 0.0:
				_state = State.STALK


func _begin_warning() -> void:
	_state = State.WARNING
	_state_timer = warn_duration
	GameState.request_shiver(warn_duration)
	AudioManager.play_sfx("red_sister_chill", -1.0, 0.02)


func _execute_invisible_weave(player: Node2D) -> void:
	_state = State.CASTING
	_state_timer = 0.55
	_cast_cd_timer = cast_cooldown
	_play_anim("cast", true)

	if not is_instance_valid(player) or not player.is_inside_tree() or GameState.in_stedding:
		return

	var dist: float = global_position.distance_to(player.global_position)
	if dist > cast_range + 80.0:
		return

	# Check cover (ruins, pillars, boulders, trees, Stone Barriers on collision layer 1)
	if not _has_line_of_sight(player.global_position):
		AudioManager.play_sfx("stone_rise", -8.0, 0.15)
		return

	# Rand was caught in the open by her invisible weave — shields him from the Source for 4s (never deals HP damage)
	GameState.silence_source(4.0)
	GameState.red_sister_hits += 1
	AudioManager.play_sfx("red_sister_bind", -1.0, 0.04)
	GameState.request_shake(8.5, 0.25)
	var parent_node: Node2D = _effects_parent if is_instance_valid(_effects_parent) else get_parent()
	WeaveEffects.spawn_bind_flash(parent_node, player.global_position + Vector2(0, -28))

	if GameState.red_sister_hits >= 3:
		GameState.trigger_game_over(
			false,
			"The Red Sister's invisible coils lock tight around Rand. Captured before he could reach the Stedding.",
			"Captured"
		)
	else:
		GameState.show_banner(
			"Shielded from the Source!",
			"Cannot channel for 4 seconds  •  Red Sister Strikes: %d / 3" % GameState.red_sister_hits,
			2.6
		)


func apply_knockback(impulse: Vector2) -> void:
	if _state == State.RETREATING:
		return
	_knockback = impulse * 0.6


func take_damage(amount: int, knockback_vec: Vector2 = Vector2.ZERO, _aggro_player: bool = true) -> void:
	if _state == State.RETREATING:
		return
	hp -= amount
	_flash_amount = 1.0
	if knockback_vec.length_squared() > 1.0:
		_knockback = knockback_vec * 0.55
	if hp <= 0:
		_begin_retreat()
	else:
		AudioManager.play_sfx("enemy_hit", -2.5, 0.08)


func force_retreat() -> void:
	if _state == State.RETREATING:
		return
	_begin_retreat(false)


func _begin_retreat(announce: bool = true) -> void:
	_state = State.RETREATING
	collision_layer = 0
	collision_mask = 0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player):
		_retreat_dir = (global_position - player.global_position).normalized()
		if _retreat_dir.length_squared() < 0.1:
			_retreat_dir = Vector2.LEFT
	else:
		_retreat_dir = Vector2.LEFT
	sprite.flip_h = _retreat_dir.x < 0.0
	_play_anim("walk", true)
	if announce:
		AudioManager.play_sfx("illusion_vanish", -2.0, 0.06)
		GameState.show_banner("The Red Sister Retreats!", "Wounded, she withdraws into the hillside mist.", 3.0)
	retreated.emit(self)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 1.4)
	tw.tween_callback(queue_free)
