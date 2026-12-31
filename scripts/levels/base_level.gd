class_name BaseLevel
extends Node2D

@export var level_title: String = "Frostfall"
@export var wave_sizes: Array[int] = [4, 6, 8]
@export var wave_spawn_intervals: Array[float] = [3.6, 3.2, 2.8]
@export var wave_rest_duration: float = 5.0
@export var arena_bounds: Rect2 = Rect2(-980, -680, 1960, 1360)

@onready var camera: Camera2D = $Camera2D
@onready var player: CharacterBody2D = $YSort/Player
@onready var ysort: Node2D = $YSort
@onready var effects_root: Node2D = $Effects
@onready var spawn_points_root: Node2D = $SpawnPoints
@onready var night_modulate: CanvasModulate = $NightModulate
@onready var snow_layer: Node2D = $SnowCanvas/SnowOverlay

var _gnarlhorn_scene: PackedScene = preload("res://scenes/entities/gnarlhorn.tscn")
var _wave_idx: int = -1
var _to_spawn_in_wave: int = 0
var _alive_real_in_wave: int = 0
var _spawn_timer: float = 0.0
var _rest_timer: float = 2.0
var _waiting_for_next_wave: bool = true
var _illusion_timer: float = 5.5
var _active_illusions: int = 0
var _shake_strength: float = 0.0
var _shake_duration: float = 0.0
var _shake_elapsed: float = 0.0
var _villagers_alive: int = 0
var _villagers_total: int = 0
var _blizzard_cycle: float = 0.0
var _base_night_color: Color = Color(0.24, 0.31, 0.48, 1.0)


func _ready() -> void:
	GameState.reset_run()
	var size_delta: int = GameState.get_wave_size_delta()
	var interval_mult: float = GameState.get_spawn_interval_multiplier()
	for i in range(wave_sizes.size()):
		wave_sizes[i] = maxi(3, wave_sizes[i] + size_delta)
	for i in range(wave_spawn_intervals.size()):
		wave_spawn_intervals[i] = maxf(1.6, wave_spawn_intervals[i] * interval_mult)
	GameState.total_waves = wave_sizes.size()
	if is_instance_valid(player) and player.has_method("set_effects_parent"):
		player.set_effects_parent(effects_root)
		camera.global_position = player.global_position

	_setup_camera_limits()
	_connect_villagers()
	GameState.shake_requested.connect(_on_shake_requested)
	GameState.show_banner(
		"Level 1: %s (%s)" % [level_title, GameState.get_difficulty_name()],
		"Protect the villagers through three waves of darkness.",
		3.6
	)


func _setup_camera_limits() -> void:
	camera.limit_left = int(arena_bounds.position.x - 60)
	camera.limit_right = int(arena_bounds.end.x + 60)
	camera.limit_top = int(arena_bounds.position.y - 60)
	camera.limit_bottom = int(arena_bounds.end.y + 60)


func _connect_villagers() -> void:
	var villagers: Array[Node] = get_tree().get_nodes_in_group("villagers")
	_villagers_total = villagers.size()
	_villagers_alive = _villagers_total
	for v in villagers:
		if v.has_signal("villager_died"):
			v.villager_died.connect(_on_villager_died)
	GameState.update_villagers(_villagers_alive, _villagers_total)


func _on_villager_died(_v: Node2D) -> void:
	_villagers_alive = maxi(0, _villagers_alive - 1)
	GameState.update_villagers(_villagers_alive, _villagers_total)
	if _villagers_alive > 0:
		GameState.show_banner("A villager has fallen!", "%d remaining by the barn." % _villagers_alive, 2.4)


func _on_shake_requested(strength: float, duration: float) -> void:
	if strength >= _shake_strength or _shake_elapsed >= _shake_duration:
		_shake_strength = strength
		_shake_duration = duration
		_shake_elapsed = 0.0


func _process(delta: float) -> void:
	_update_camera(delta)
	if GameState.is_game_over:
		return

	GameState.elapsed_time += delta
	_update_blizzard_atmosphere(delta)
	_update_waves(delta)
	_update_taint_illusions(delta)


func _update_camera(delta: float) -> void:
	if is_instance_valid(player):
		camera.global_position = camera.global_position.lerp(player.global_position, clampf(delta * 7.5, 0.0, 1.0))

	if _shake_elapsed < _shake_duration:
		_shake_elapsed += delta
		var frac: float = 1.0 - clampf(_shake_elapsed / maxf(_shake_duration, 0.01), 0.0, 1.0)
		var mag: float = _shake_strength * frac
		camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		camera.offset = Vector2.ZERO


func _update_blizzard_atmosphere(delta: float) -> void:
	# Subtle cold snowstorm dimming swells periodically while keeping lanterns readable
	_blizzard_cycle += delta
	var storm_wave: float = pow(maxf(0.0, sin(_blizzard_cycle * 0.14 - 0.9)), 3.0)
	if night_modulate:
		var dim_col := Color(0.14, 0.19, 0.34, 1.0)
		night_modulate.color = _base_night_color.lerp(dim_col, storm_wave * 0.55)
	if snow_layer and snow_layer.has_method("set_intensity"):
		snow_layer.set_intensity(0.45 + storm_wave * 0.55)


func _update_waves(delta: float) -> void:
	if _waiting_for_next_wave:
		_rest_timer -= delta
		if _rest_timer <= 0.0:
			_start_next_wave()
		return

	if _to_spawn_in_wave > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_gnarlhorn(false)
			_to_spawn_in_wave -= 1
			var interval: float = wave_spawn_intervals[clampi(_wave_idx, 0, wave_spawn_intervals.size() - 1)]
			_spawn_timer = interval * randf_range(0.85, 1.15)


func _start_next_wave() -> void:
	_wave_idx += 1
	if _wave_idx >= wave_sizes.size():
		if _villagers_alive >= 1:
			GameState.trigger_game_over(true, "Dawn breaks over Frostfall. %d of %d villagers survived." % [_villagers_alive, _villagers_total])
		return

	_waiting_for_next_wave = false
	_to_spawn_in_wave = wave_sizes[_wave_idx]
	_alive_real_in_wave = _to_spawn_in_wave
	_spawn_timer = 0.4
	GameState.update_wave_status(_wave_idx + 1, wave_sizes.size(), _alive_real_in_wave)
	AudioManager.play_sfx("wave_horn", -2.0, 0.04)
	GameState.show_banner("Wave %d of %d" % [_wave_idx + 1, wave_sizes.size()], "%d Gnarlhorns emerge from the dark." % _to_spawn_in_wave, 3.0)


func _update_taint_illusions(delta: float) -> void:
	if GameState.taint < 50.0:
		return
	var max_illusions: int = 2 if GameState.taint < 75.0 else 3
	if _active_illusions >= max_illusions:
		return
	_illusion_timer -= delta
	if _illusion_timer <= 0.0:
		_illusion_timer = randf_range(6.0, 10.0) if GameState.taint < 75.0 else randf_range(4.2, 7.5)
		_spawn_gnarlhorn(true)


func _spawn_gnarlhorn(is_illusion: bool) -> void:
	var spawn_pos: Vector2 = _pick_spawn_position(is_illusion)
	var enemy: CharacterBody2D = _gnarlhorn_scene.instantiate() as CharacterBody2D
	enemy.position = spawn_pos
	enemy.configure(is_illusion, effects_root)
	enemy.died.connect(_on_gnarlhorn_died)
	ysort.add_child(enemy)
	if is_illusion:
		_active_illusions += 1


func _pick_spawn_position(near_player: bool) -> Vector2:
	var markers: Array[Node] = spawn_points_root.get_children()
	if markers.is_empty():
		return Vector2(-750, 0)
	if near_player and is_instance_valid(player):
		# Spawn false Gnarlhorns just beyond lantern light around Corin
		for _i in range(6):
			var ang: float = randf() * TAU
			var pos: Vector2 = player.global_position + Vector2(cos(ang), sin(ang)) * randf_range(340.0, 480.0)
			if arena_bounds.grow(-80.0).has_point(pos):
				return pos
	var chosen: Node2D = markers[randi() % markers.size()] as Node2D
	return chosen.global_position + Vector2(randf_range(-36, 36), randf_range(-36, 36))


func _on_gnarlhorn_died(_enemy: Node2D, was_illusion: bool) -> void:
	if was_illusion:
		_active_illusions = maxi(0, _active_illusions - 1)
		return
	_alive_real_in_wave = maxi(0, _alive_real_in_wave - 1)
	GameState.update_wave_status(_wave_idx + 1, wave_sizes.size(), _alive_real_in_wave)
	if _alive_real_in_wave <= 0 and _to_spawn_in_wave <= 0 and not GameState.is_game_over:
		if _wave_idx + 1 >= wave_sizes.size():
			if _villagers_alive >= 1:
				GameState.trigger_game_over(true, "Dawn breaks over Frostfall. %d of %d villagers survived." % [_villagers_alive, _villagers_total])
		else:
			_waiting_for_next_wave = true
			_rest_timer = wave_rest_duration
			GameState.show_banner("Wave %d Cleared" % (_wave_idx + 1), "Catch your breath before the next onslaught.", 3.2)
