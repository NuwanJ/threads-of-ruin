extends Node2D

@export var level_title: String = "The Stedding"
@export var arena_bounds: Rect2 = Rect2(-1350, -760, 2700, 1520)
@export var stedding_edge_x: float = 720.0

@onready var camera: Camera2D = $Camera2D
@onready var player: CharacterBody2D = $YSort/Player
@onready var ysort: Node2D = $YSort
@onready var effects_root: Node2D = $Effects
@onready var stedding_edge_trigger: Area2D = $SteddingEdgeTrigger

var _trolloc_scene: PackedScene = preload("res://scenes/entities/trolloc.tscn")
var _myrddraal_scene: PackedScene = preload("res://scenes/entities/myrddraal.tscn")
var _red_sister_scene: PackedScene = preload("res://scenes/entities/red_sister.tscn")
var _villager_scene: PackedScene = preload("res://scenes/entities/villager.tscn")

var _shake_strength: float = 0.0
var _shake_duration: float = 0.0
var _shake_elapsed: float = 0.0
var _shiver_timer: float = 0.0
var _illusion_timer: float = 6.5
var _active_illusions: int = 0

var _red_sister: CharacterBody2D = null
var _myrddraal: CharacterBody2D = null
var _choice_triggered: bool = false
var _last_stand_active: bool = false
var _last_stand_enemies_left: int = 0
var _villagers_alive: int = 0
var _villagers_total: int = 0


func _ready() -> void:
	GameState.init_level_state(2)
	AudioManager.play_bgm("res://assets/audio/bgm_stedding.mp3")

	if is_instance_valid(player) and player.has_method("set_effects_parent"):
		player.set_effects_parent(effects_root)
		camera.global_position = player.global_position

	_setup_camera_limits()
	_spawn_pursuers()

	stedding_edge_trigger.body_entered.connect(_on_stedding_edge_entered)
	GameState.shake_requested.connect(_on_shake_requested)
	GameState.shiver_requested.connect(_on_shiver_requested)
	GameState.stedding_choice_made.connect(_on_stedding_choice_made)

	_update_objective_hud()
	GameState.show_banner(
		"Level 3: %s" % level_title,
		"Cross the ruined hillside to the Stedding. Duck behind stone ruins when you feel the chill.",
		4.4
	)


func _setup_camera_limits() -> void:
	camera.limit_left = int(arena_bounds.position.x - 40)
	camera.limit_right = int(arena_bounds.end.x + 40)
	camera.limit_top = int(arena_bounds.position.y - 40)
	camera.limit_bottom = int(arena_bounds.end.y + 40)


func _spawn_pursuers() -> void:
	# Red Sister stalking across the hillside
	_red_sister = _red_sister_scene.instantiate() as CharacterBody2D
	_red_sister.position = Vector2(-520, -210)
	_red_sister.configure(effects_root, stedding_edge_x)
	ysort.add_child(_red_sister)

	# Pursuing Trollocs chasing Rand from behind and the flanks
	var trolloc_positions: Array[Vector2] = [
		Vector2(-1240, -220),
		Vector2(-1210, 210),
		Vector2(-680, 340),
		Vector2(-180, -320),
		Vector2(190, 260),
	]
	var pack_members: Array[Node2D] = []
	for pos in trolloc_positions:
		var g: CharacterBody2D = _trolloc_scene.instantiate() as CharacterBody2D
		g.position = pos
		g.configure(false, effects_root)
		g.set_stedding_boundary(stedding_edge_x)
		g.died.connect(_on_enemy_died)
		ysort.add_child(g)
		pack_members.append(g)

	# One Myrddraal hunting Rand across the hillside
	_myrddraal = _myrddraal_scene.instantiate() as CharacterBody2D
	_myrddraal.position = Vector2(-260, 120)
	var empty_pack: Array[Node2D] = []
	_myrddraal.configure_pack(-1, empty_pack, effects_root, true)
	_myrddraal.set_stedding_boundary(stedding_edge_x)
	_myrddraal.died.connect(_on_myrddraal_died)
	ysort.add_child(_myrddraal)


func _on_stedding_edge_entered(body: Node2D) -> void:
	if _choice_triggered or GameState.is_game_over:
		return
	if body != player and not body.is_in_group("player"):
		return
	_choice_triggered = true
	stedding_edge_trigger.set_deferred("monitoring", false)
	call_deferred("_trigger_stedding_edge_event")


func _trigger_stedding_edge_event() -> void:
	if GameState.is_game_over:
		return
	AudioManager.play_sfx("stedding_chime", -1.5, 0.03)
	_spawn_villagers_under_attack()
	GameState.stedding_choice_requested.emit()


func _spawn_villagers_under_attack() -> void:
	var v_positions: Array[Vector2] = [
		Vector2(340, -85),
		Vector2(390, 10),
		Vector2(335, 95),
	]
	_villagers_total = v_positions.size()
	_villagers_alive = _villagers_total
	for pos in v_positions:
		var v: CharacterBody2D = _villager_scene.instantiate() as CharacterBody2D
		v.position = pos
		if v.has_signal("villager_died"):
			v.villager_died.connect(_on_villager_died)
		ysort.add_child(v)


func _on_stedding_choice_made(entered_stedding: bool) -> void:
	if GameState.is_game_over:
		return
	if entered_stedding:
		# Move Rand into the sanctuary and trigger Refuge ending
		if is_instance_valid(player):
			player.global_position.x = maxf(player.global_position.x, stedding_edge_x + 90.0)
		GameState.set_in_stedding(true)
		AudioManager.play_sfx("stedding_chime", 0.0, 0.02)
		GameState.trigger_game_over(
			true,
			"Rand steps beneath the ancient boughs. The beasts halt at the treeline and the Taint falls quiet — yet the Source is gone from him forever. Safe, at the cost of those left behind.",
			"Ending: Refuge"
		)
		return

	# TURN BACK: One last wave of enemies to save the villagers!
	_last_stand_active = true
	if is_instance_valid(_red_sister) and _red_sister.has_method("force_retreat"):
		_red_sister.force_retreat()

	# Spawn final wave of Trollocs closing in on the villagers (scaled by difficulty)
	var wave_spawns: Array[Vector2] = [
		Vector2(-40, -240),
		Vector2(-60, 220),
		Vector2(80, -340),
		Vector2(110, 320),
		Vector2(-120, 0),
	]
	if GameState.difficulty == GameState.Difficulty.SOLDIER:
		wave_spawns.resize(4)
	elif GameState.difficulty == GameState.Difficulty.ASHAMAN:
		wave_spawns.append(Vector2(-180, -150))
		wave_spawns.append(Vector2(-180, 150))

	for pos in wave_spawns:
		var g: CharacterBody2D = _trolloc_scene.instantiate() as CharacterBody2D
		g.position = pos
		g.configure(false, effects_root)
		g.set_stedding_boundary(stedding_edge_x)
		g.died.connect(_on_enemy_died)
		ysort.add_child(g)

	# Count all currently alive real foes (Trollocs + Myrddraal)
	_recount_last_stand_enemies()
	AudioManager.play_sfx("wave_horn", -1.5, 0.04)
	GameState.show_banner(
		"Turn Back — Final Stand!",
		"Defeat the last wave to save the %d villagers!" % _villagers_alive,
		3.6
	)
	_update_objective_hud()


func _on_villager_died(_v: Node2D) -> void:
	_villagers_alive = maxi(0, _villagers_alive - 1)
	if _villagers_alive <= 0 and not GameState.is_game_over:
		GameState.trigger_game_over(false, "The villagers fell on the hillside before the wave could be broken.", "Lost to the Night")
	elif _villagers_alive > 0:
		GameState.show_banner("A villager has fallen!", "%d remaining on the hillside." % _villagers_alive, 2.2)
		_update_objective_hud()


func _on_enemy_died(_enemy: Node2D, was_illusion: bool) -> void:
	if was_illusion:
		_active_illusions = maxi(0, _active_illusions - 1)
		return
	if _last_stand_active:
		call_deferred("_check_last_stand_victory")


func _on_myrddraal_died(_enemy: Node2D) -> void:
	if _last_stand_active:
		call_deferred("_check_last_stand_victory")


func _recount_last_stand_enemies() -> void:
	var count: int = 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.is_inside_tree():
			continue
		if e.is_in_group("red_sisters"):
			continue
		if e.get("is_false_illusion") == true:
			continue
		if e.has_method("is_alive") and e.is_alive():
			count += 1
	_last_stand_enemies_left = count


func _check_last_stand_victory() -> void:
	if not _last_stand_active or GameState.is_game_over:
		return
	_recount_last_stand_enemies()
	_update_objective_hud()
	if _last_stand_enemies_left <= 0 and _villagers_alive >= 1:
		AudioManager.play_sfx("stedding_chime", 0.0, 0.02)
		if GameState.taint < 75.0:
			GameState.trigger_game_over(
				true,
				"The final onslaught breaks against Rand's weaves. %d of %d villagers reach the Stedding alive — and Rand still holds fast to his mind." % [_villagers_alive, _villagers_total],
				"Ending: Protector"
			)
		else:
			GameState.trigger_game_over(
				true,
				"The final wave lies broken and %d of %d villagers survive, yet the Taint has carved too deep into Rand's soul. Saved by a hero already slipping into madness." % [_villagers_alive, _villagers_total],
				"Ending: Broken Hero"
			)


func _on_shake_requested(strength: float, duration: float) -> void:
	if strength >= _shake_strength or _shake_elapsed >= _shake_duration:
		_shake_strength = strength
		_shake_duration = duration
		_shake_elapsed = 0.0


func _on_shiver_requested(duration: float) -> void:
	_shiver_timer = maxf(_shiver_timer, duration)


func _process(delta: float) -> void:
	_update_camera(delta)
	if GameState.is_game_over:
		return

	GameState.elapsed_time += delta

	# Inside the Stedding, the Source does not work
	if is_instance_valid(player):
		GameState.set_in_stedding(player.global_position.x >= stedding_edge_x)

	_update_objective_hud()
	_update_taint_illusions(delta)


func _update_objective_hud() -> void:
	if _last_stand_active:
		GameState.update_objective(
			"Final Stand — %d Foes Left" % _last_stand_enemies_left,
			"Villagers Alive: %d / %d" % [_villagers_alive, _villagers_total]
		)
	else:
		var dist_str: String = ""
		if is_instance_valid(player):
			var meters: int = maxi(0, int(round((stedding_edge_x - player.global_position.x) / 14.0)))
			dist_str = "Stedding East: %dm  •  Red Sister Strikes: %d / 3" % [meters, GameState.red_sister_hits]
		GameState.update_objective("Level 3 — The Stedding", dist_str)


func _update_camera(delta: float) -> void:
	if is_instance_valid(player):
		camera.global_position = camera.global_position.lerp(player.global_position, clampf(delta * 7.5, 0.0, 1.0))

	var total_offset := Vector2.ZERO
	if _shake_elapsed < _shake_duration:
		_shake_elapsed += delta
		var frac: float = 1.0 - clampf(_shake_elapsed / maxf(_shake_duration, 0.01), 0.0, 1.0)
		var mag: float = _shake_strength * frac
		total_offset += Vector2(randf_range(-mag, mag), randf_range(-mag, mag))

	if _shiver_timer > 0.0:
		_shiver_timer = maxf(0.0, _shiver_timer - delta)
		# Rapid chilling micro-shiver warning 1 second before Red Sister casts
		var shiver_mag: float = 3.8
		total_offset += Vector2(sin(_shiver_timer * 85.0) * shiver_mag, cos(_shiver_timer * 97.0) * shiver_mag * 0.65)

	camera.offset = total_offset


func _update_taint_illusions(delta: float) -> void:
	if GameState.taint < 50.0 or GameState.in_stedding or not is_instance_valid(player):
		return
	var max_illusions: int = 2 if GameState.taint < 75.0 else 3
	if _active_illusions >= max_illusions:
		return
	_illusion_timer -= delta
	if _illusion_timer <= 0.0:
		_illusion_timer = randf_range(6.5, 10.5)
		var ang: float = randf() * TAU
		var pos: Vector2 = player.global_position + Vector2(cos(ang), sin(ang)) * randf_range(330.0, 450.0)
		if arena_bounds.grow(-80.0).has_point(pos) and pos.x < stedding_edge_x - 40.0:
			var enemy: CharacterBody2D = _trolloc_scene.instantiate() as CharacterBody2D
			enemy.position = pos
			enemy.configure(true, effects_root)
			enemy.set_stedding_boundary(stedding_edge_x)
			enemy.died.connect(_on_enemy_died)
			ysort.add_child(enemy)
			_active_illusions += 1
