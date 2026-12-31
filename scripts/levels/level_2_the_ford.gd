extends Node2D

@export var level_title: String = "The Ford"
@export var arena_bounds: Rect2 = Rect2(-1300, -760, 2600, 1520)

@onready var camera: Camera2D = $Camera2D
@onready var player: CharacterBody2D = $YSort/Player
@onready var ysort: Node2D = $YSort
@onready var effects_root: Node2D = $Effects
@onready var ford_goal: Area2D = $FordGoal

var _gnarlhorn_scene: PackedScene = preload("res://scenes/entities/gnarlhorn.tscn")
var _duskblade_scene: PackedScene = preload("res://scenes/entities/duskblade.tscn")

var _shake_strength: float = 0.0
var _shake_duration: float = 0.0
var _shake_elapsed: float = 0.0
var _illusion_timer: float = 6.0
var _active_illusions: int = 0
var _duskblades_alive: int = 0


func _ready() -> void:
	GameState.init_level_state(1)
	AudioManager.play_bgm("res://assets/audio/bgm_the_ford.mp3")

	if is_instance_valid(player) and player.has_method("set_effects_parent"):
		player.set_effects_parent(effects_root)
		camera.global_position = player.global_position

	_setup_camera_limits()
	_spawn_patrolling_packs()
	ford_goal.body_entered.connect(_on_ford_goal_entered)
	GameState.shake_requested.connect(_on_shake_requested)

	_update_objective_hud()
	GameState.show_banner(
		"Level 2: %s" % level_title,
		"Cross the dark forest and reach the ford on the far bank of the river.",
		4.0
	)


func _setup_camera_limits() -> void:
	camera.limit_left = int(arena_bounds.position.x - 40)
	camera.limit_right = int(arena_bounds.end.x + 40)
	camera.limit_top = int(arena_bounds.position.y - 40)
	camera.limit_bottom = int(arena_bounds.end.y + 40)


func _spawn_patrolling_packs() -> void:
	# Three Duskblades, each linked to one patrolling pack of 4 Gnarlhorns
	var pack_configs: Array[Dictionary] = [
		{
			"id": 1,
			"duskblade_pos": Vector2(-430, -140),
			"waypoints": [
				Vector2(-540, -250),
				Vector2(-240, -250),
				Vector2(-240, 120),
				Vector2(-540, 120),
			],
		},
		{
			"id": 2,
			"duskblade_pos": Vector2(110, 190),
			"waypoints": [
				Vector2(-40, 320),
				Vector2(290, 290),
				Vector2(280, -40),
				Vector2(-40, 20),
			],
		},
		{
			"id": 3,
			"duskblade_pos": Vector2(470, -60),
			"waypoints": [
				Vector2(360, -280),
				Vector2(560, -180),
				Vector2(560, 170),
				Vector2(350, 120),
			],
		},
	]

	var formation_offsets: Array[Vector2] = [
		Vector2(-46, -34),
		Vector2(46, -34),
		Vector2(-46, 36),
		Vector2(46, 36),
	]

	_duskblades_alive = pack_configs.size()

	for cfg in pack_configs:
		var pid: int = int(cfg["id"])
		var wps: Array = cfg["waypoints"]
		var wp_vecs: Array[Vector2] = []
		for p in wps:
			wp_vecs.append(p as Vector2)

		var pack_members: Array[Node2D] = []
		var start_anchor: Vector2 = wp_vecs[0]
		for i in range(4):
			var g: CharacterBody2D = _gnarlhorn_scene.instantiate() as CharacterBody2D
			var offset: Vector2 = formation_offsets[i]
			g.position = start_anchor + offset
			var shifted_wps: Array[Vector2] = []
			for wp in wp_vecs:
				shifted_wps.append(wp + offset)
			g.configure_patrol(shifted_wps, pid, effects_root)
			ysort.add_child(g)
			pack_members.append(g)

		var db: CharacterBody2D = _duskblade_scene.instantiate() as CharacterBody2D
		db.position = cfg["duskblade_pos"] as Vector2
		db.configure_pack(pid, pack_members, effects_root, false)
		db.died.connect(_on_duskblade_died)
		ysort.add_child(db)


func _on_duskblade_died(_enemy: Node2D) -> void:
	_duskblades_alive = maxi(0, _duskblades_alive - 1)
	_update_objective_hud()


func _on_ford_goal_entered(body: Node2D) -> void:
	if GameState.is_game_over:
		return
	if body == player or body.is_in_group("player"):
		ford_goal.set_deferred("monitoring", false)
		call_deferred("_complete_ford_crossing")


func _complete_ford_crossing() -> void:
	if GameState.is_game_over:
		return
	AudioManager.play_sfx("grove_chime", -1.5, 0.03)
	GameState.trigger_game_over(
		true,
		"Corin crosses the shallow ford into the far bank, leaving the shadow-haunted forest behind.",
		"The Ford Crossed"
	)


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
	_update_objective_hud()
	_update_taint_illusions(delta)


func _update_objective_hud() -> void:
	var dist_str: String = ""
	if is_instance_valid(player) and is_instance_valid(ford_goal):
		var meters: int = maxi(0, int(round(player.global_position.distance_to(ford_goal.global_position) / 14.0)))
		dist_str = "Ford East: %dm  •  Duskblades: %d" % [meters, _duskblades_alive]
	GameState.update_objective("Level 2 — The Ford", dist_str)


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


func _update_taint_illusions(delta: float) -> void:
	if GameState.taint < 50.0 or not is_instance_valid(player):
		return
	var max_illusions: int = 2 if GameState.taint < 75.0 else 3
	if _active_illusions >= max_illusions:
		return
	_illusion_timer -= delta
	if _illusion_timer <= 0.0:
		_illusion_timer = randf_range(6.5, 10.5)
		var ang: float = randf() * TAU
		var pos: Vector2 = player.global_position + Vector2(cos(ang), sin(ang)) * randf_range(330.0, 460.0)
		if arena_bounds.grow(-80.0).has_point(pos):
			var enemy: CharacterBody2D = _gnarlhorn_scene.instantiate() as CharacterBody2D
			enemy.position = pos
			enemy.configure(true, effects_root)
			enemy.died.connect(_on_illusion_died)
			ysort.add_child(enemy)
			_active_illusions += 1


func _on_illusion_died(_enemy: Node2D, was_illusion: bool) -> void:
	if was_illusion:
		_active_illusions = maxi(0, _active_illusions - 1)
