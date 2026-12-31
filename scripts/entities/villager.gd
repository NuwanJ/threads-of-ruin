extends CharacterBody2D

signal villager_died(villager: Node2D)

@export var max_hp: int = 3
@export var wander_radius: float = 26.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var shadow: Sprite2D = $Shadow

var hp: int = 3
var _alive: bool = true
var _home_pos: Vector2 = Vector2.ZERO
var _wander_target: Vector2 = Vector2.ZERO
var _wander_timer: float = 1.5
var _disguise_timer: float = 3.0
var _is_disguised: bool = false
var _villager_frames: SpriteFrames = null
var _villager_meta: Dictionary = {}
var _gnarlhorn_frames: SpriteFrames = null
var _gnarlhorn_meta: Dictionary = {}
var _shader_mat: ShaderMaterial = null
var _outline_target: float = 0.0
var _outline_current: float = 0.0
var _flash_amount: float = 0.0


func _ready() -> void:
	hp = max_hp
	_home_pos = global_position
	_wander_target = _home_pos
	add_to_group("villagers")
	_setup_animations()
	_setup_shader()
	shadow.visible = true
	GameState.channelling_changed.connect(_on_channelling_changed)
	GameState.taint_changed.connect(_on_taint_changed)
	_apply_appearance(false)


func _setup_animations() -> void:
	var v_specs: Array[Dictionary] = [
		{"name": "idle", "folder": "villager_idle", "loop": true, "default_fps": 8.0},
	]
	var v_built: Dictionary = AnimLoader.build_sprite_frames(v_specs, "res://assets/sprites/villager_idle.png")
	_villager_frames = v_built["sprite_frames"]
	_villager_meta = v_built["meta"]

	var g_specs: Array[Dictionary] = [
		{"name": "walk", "folder": "gnarlhorn_walk", "loop": true, "default_fps": 8.0},
	]
	var g_built: Dictionary = AnimLoader.build_sprite_frames(g_specs, "res://assets/sprites/gnarlhorn_idle.png")
	_gnarlhorn_frames = g_built["sprite_frames"]
	_gnarlhorn_meta = g_built["meta"]


func _setup_shader() -> void:
	var sh: Shader = load("res://assets/shaders/enemy_outline.gdshader")
	if sh:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh
		sprite.material = _shader_mat


func _on_channelling_changed(active: bool) -> void:
	_outline_target = 1.0 if (active and _is_disguised) else 0.0


func _on_taint_changed(taint: float) -> void:
	if taint < 75.0 and _is_disguised:
		_apply_appearance(false)


func _apply_appearance(disguised: bool) -> void:
	_is_disguised = disguised
	if _is_disguised:
		sprite.sprite_frames = _gnarlhorn_frames
		AnimLoader.apply_anim_offset(sprite, _gnarlhorn_meta, "walk")
		sprite.play("walk")
		sprite.speed_scale = 0.35
		_outline_target = 1.0 if GameState.is_channelling else 0.0
	else:
		sprite.sprite_frames = _villager_frames
		AnimLoader.apply_anim_offset(sprite, _villager_meta, "idle")
		sprite.play("idle")
		sprite.speed_scale = 1.0
		_outline_target = 0.0
	# Villagers ALWAYS cast a shadow, even when hallucinated as Gnarlhorns
	shadow.visible = true


func is_alive() -> bool:
	return _alive


func is_hallucinated() -> bool:
	return _is_disguised


func _physics_process(delta: float) -> void:
	_outline_current = lerpf(_outline_current, _outline_target, clampf(delta * 10.0, 0.0, 1.0))
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - delta * 4.0)
	if _shader_mat:
		_shader_mat.set_shader_parameter("outline_strength", _outline_current)
		_shader_mat.set_shader_parameter("flash_amount", _flash_amount)

	if not _alive or GameState.is_game_over:
		velocity = Vector2.ZERO
		return

	# At 75+ Taint, villagers sometimes visually appear as Gnarlhorns
	if GameState.taint >= 75.0:
		_disguise_timer -= delta
		if _disguise_timer <= 0.0:
			_disguise_timer = randf_range(4.0, 7.5)
			var chance: float = 0.65 if GameState.taint >= 88.0 else 0.48
			_apply_appearance(randf() < chance)

	# Nervous huddled pacing near the barn — never approaches or attacks Corin
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(2.2, 4.5)
		var angle: float = randf() * TAU
		var r: float = randf() * wander_radius
		_wander_target = _home_pos + Vector2(cos(angle), sin(angle) * 0.65) * r

	var diff: Vector2 = _wander_target - global_position
	if diff.length() > 4.0:
		velocity = diff.normalized() * 22.0
		if absf(velocity.x) > 0.5:
			sprite.flip_h = velocity.x < 0.0
		move_and_slide()
	else:
		velocity = Vector2.ZERO


func take_damage(amount: int) -> void:
	if not _alive or GameState.is_game_over:
		return
	hp -= amount
	_flash_amount = 1.0
	AudioManager.play_sfx("villager_hurt", -1.5, 0.1)
	if hp <= 0:
		_alive = false
		collision_layer = 0
		collision_mask = 0
		villager_died.emit(self)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color(0.5, 0.25, 0.25, 0.0), 0.7)
		tw.tween_callback(queue_free)
