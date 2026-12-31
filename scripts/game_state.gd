extends Node

signal health_changed(current: int, maximum: int)
signal taint_changed(taint: float)
signal channelling_changed(active: bool)
signal threads_changed(threads: Array[int])
signal wave_changed(wave_index: int, total_waves: int, remaining_enemies: int)
signal villagers_changed(alive_count: int, total_count: int)
signal objective_changed(primary_text: String, secondary_text: String)
signal status_changed(status_text: String, color: Color)
signal shake_requested(strength: float, duration: float)
signal shiver_requested(duration: float)
signal game_ended(won: bool, reason: String)
signal banner_requested(title: String, subtitle: String, duration: float)
signal stedding_choice_requested()
signal stedding_choice_made(entered_stedding: bool)

enum ThreadType {
	FIRE = 1,
	AIR = 2,
	EARTH = 3,
}

const MAX_HEALTH: int = 100
const MAX_TAINT: float = 100.0
const TAINT_PER_SECOND: float = 0.1
const TAINT_PER_WEAVE: float = 1.0

enum Difficulty {
	SOLDIER = 0,
	DEDICATED = 1,
	ASHAMAN = 2,
}

const DIFFICULTY_CONFIGS: Array[Dictionary] = [
	{
		"id": "soldier",
		"name": "Soldier",
		"tier": "Easy",
		"summary": "Forgiving pace  •  0.75× enemy damage  •  Slower wind-ups & gentler waves",
		"damage_mult": 0.75,
		"speed_mult": 0.88,
		"windup_mult": 1.20,
		"spawn_interval_mult": 1.22,
		"wave_extra": -1,
		"red_sister_cd_mult": 1.22,
		"red_sister_warn_mult": 1.15,
	},
	{
		"id": "dedicated",
		"name": "Dedicated",
		"tier": "Normal",
		"summary": "Balanced survival  •  1.0× enemy damage  •  Standard pace & waves",
		"damage_mult": 1.0,
		"speed_mult": 1.0,
		"windup_mult": 1.0,
		"spawn_interval_mult": 1.0,
		"wave_extra": 0,
		"red_sister_cd_mult": 1.0,
		"red_sister_warn_mult": 1.0,
	},
	{
		"id": "ashaman",
		"name": "Asha'man",
		"tier": "Hard",
		"summary": "Relentless darkness  •  1.30× enemy damage  •  Faster strikes & larger waves",
		"damage_mult": 1.30,
		"speed_mult": 1.14,
		"windup_mult": 0.84,
		"spawn_interval_mult": 0.80,
		"wave_extra": 2,
		"red_sister_cd_mult": 0.82,
		"red_sister_warn_mult": 0.88,
	},
]

# Structured level registry for all three chapters
const LEVELS: Array[Dictionary] = [
	{
		"id": "level_1",
		"name": "Winternight",
		"scene": "res://scenes/levels/level_1_winternight.tscn",
	},
	{
		"id": "level_2",
		"name": "Taren Ferry",
		"scene": "res://scenes/levels/level_2_taren_ferry.tscn",
	},
	{
		"id": "level_3",
		"name": "The Stedding",
		"scene": "res://scenes/levels/level_3_stedding.tscn",
	},
]

var difficulty: int = Difficulty.DEDICATED
var current_level_index: int = 0
var level_entry_taint: float = 0.0
var player_health: int = MAX_HEALTH
var taint: float = 0.0
var is_channelling: bool = false
var selected_threads: Array[int] = []
var current_wave: int = 0
var total_waves: int = 3
var remaining_enemies: int = 0
var villagers_alive: int = 3
var villagers_total: int = 3
var is_game_over: bool = false
var player_won: bool = false
var end_reason: String = ""
var ending_title: String = ""
var elapsed_time: float = 0.0
var enemies_slain: int = 0
var weaves_cast: int = 0

# Level 2 & 3 mechanics state
var source_silenced_timer: float = 0.0
var in_stedding: bool = false
var red_sister_hits: int = 0


func set_difficulty(diff_idx: int) -> void:
	difficulty = clampi(diff_idx, 0, DIFFICULTY_CONFIGS.size() - 1)


func get_difficulty_config() -> Dictionary:
	return DIFFICULTY_CONFIGS[clampi(difficulty, 0, DIFFICULTY_CONFIGS.size() - 1)]


func get_difficulty_name() -> String:
	var cfg: Dictionary = get_difficulty_config()
	return str(cfg.get("name", "Dedicated"))


func get_difficulty_tier() -> String:
	var cfg: Dictionary = get_difficulty_config()
	return str(cfg.get("tier", "Normal"))


func get_enemy_damage_multiplier() -> float:
	var cfg: Dictionary = get_difficulty_config()
	return float(cfg.get("damage_mult", 1.0))


func get_enemy_speed_multiplier() -> float:
	var cfg: Dictionary = get_difficulty_config()
	return float(cfg.get("speed_mult", 1.0))


func get_enemy_windup_multiplier() -> float:
	var cfg: Dictionary = get_difficulty_config()
	return float(cfg.get("windup_mult", 1.0))


func get_spawn_interval_multiplier() -> float:
	var cfg: Dictionary = get_difficulty_config()
	return float(cfg.get("spawn_interval_mult", 1.0))


func get_wave_size_delta() -> int:
	var cfg: Dictionary = get_difficulty_config()
	return int(cfg.get("wave_extra", 0))


func get_red_sister_cooldown_multiplier() -> float:
	var cfg: Dictionary = get_difficulty_config()
	return float(cfg.get("red_sister_cd_mult", 1.0))


func get_red_sister_warn_multiplier() -> float:
	var cfg: Dictionary = get_difficulty_config()
	return float(cfg.get("red_sister_warn_mult", 1.0))


func _process(delta: float) -> void:
	if is_game_over:
		return
	if source_silenced_timer > 0.0:
		source_silenced_timer = maxf(0.0, source_silenced_timer - delta)


func reset_run() -> void:
	current_level_index = 0
	level_entry_taint = 0.0
	player_health = MAX_HEALTH
	taint = 0.0
	is_channelling = false
	selected_threads.clear()
	current_wave = 0
	total_waves = 3
	remaining_enemies = 0
	villagers_alive = 3
	villagers_total = 3
	is_game_over = false
	player_won = false
	end_reason = ""
	ending_title = ""
	elapsed_time = 0.0
	enemies_slain = 0
	weaves_cast = 0
	source_silenced_timer = 0.0
	in_stedding = false
	red_sister_hits = 0
	health_changed.emit(player_health, MAX_HEALTH)
	taint_changed.emit(taint)
	channelling_changed.emit(false)
	threads_changed.emit(selected_threads.duplicate())
	villagers_changed.emit(villagers_alive, villagers_total)
	wave_changed.emit(current_wave, total_waves, remaining_enemies)
	status_changed.emit("", Color.WHITE)


func prepare_level_transition(next_level_idx: int, carry_taint: bool = true) -> void:
	current_level_index = clampi(next_level_idx, 0, LEVELS.size() - 1)
	level_entry_taint = taint if carry_taint else 0.0
	player_health = MAX_HEALTH
	is_channelling = false
	selected_threads.clear()
	is_game_over = false
	player_won = false
	end_reason = ""
	ending_title = ""
	source_silenced_timer = 0.0
	in_stedding = false
	red_sister_hits = 0


func start_mission(level_idx: int) -> void:
	reset_run()
	current_level_index = clampi(level_idx, 0, LEVELS.size() - 1)
	level_entry_taint = 0.0


func init_level_state(level_idx: int) -> void:
	current_level_index = clampi(level_idx, 0, LEVELS.size() - 1)
	player_health = MAX_HEALTH
	taint = clampf(level_entry_taint, 0.0, MAX_TAINT - 1.0)
	is_channelling = false
	selected_threads.clear()
	is_game_over = false
	player_won = false
	end_reason = ""
	ending_title = ""
	source_silenced_timer = 0.0
	in_stedding = false
	red_sister_hits = 0
	health_changed.emit(player_health, MAX_HEALTH)
	taint_changed.emit(taint)
	channelling_changed.emit(false)
	threads_changed.emit(selected_threads.duplicate())
	status_changed.emit("", Color.WHITE)


func can_channel() -> bool:
	return not is_game_over and source_silenced_timer <= 0.0 and not in_stedding


func silence_source(duration: float) -> void:
	if duration <= 0.0:
		return
	source_silenced_timer = maxf(source_silenced_timer, duration)
	set_channelling(false)


func set_in_stedding(inside: bool) -> void:
	if in_stedding == inside:
		return
	in_stedding = inside
	if in_stedding:
		set_channelling(false)


func add_taint(amount: float) -> void:
	if is_game_over or amount <= 0.0:
		return
	var prev_bucket: int = int(taint / 25.0)
	taint = clampf(taint + amount, 0.0, MAX_TAINT)
	var new_bucket: int = int(taint / 25.0)
	taint_changed.emit(taint)
	if new_bucket > prev_bucket and taint < MAX_TAINT:
		request_shake(9.0, 0.35)
	if taint >= MAX_TAINT:
		trigger_game_over(false, "Rand's mind shatters beneath the oily dark of the Source.")


func damage_player(amount: int) -> void:
	if is_game_over or amount <= 0:
		return
	player_health = maxi(0, player_health - amount)
	health_changed.emit(player_health, MAX_HEALTH)
	var shake_mag: float = clampf(6.0 + float(amount) * 0.2, 7.0, 14.0)
	request_shake(shake_mag, 0.25)
	if player_health <= 0:
		trigger_game_over(false, "Rand al'Thor has fallen to the darkness.")


func set_channelling(active: bool) -> void:
	if is_game_over or (active and not can_channel()):
		active = false
	if is_channelling == active:
		return
	is_channelling = active
	if not is_channelling and not selected_threads.is_empty():
		selected_threads.clear()
		threads_changed.emit(selected_threads.duplicate())
	channelling_changed.emit(is_channelling)


func push_thread(thread_type: int) -> void:
	if is_game_over or not is_channelling or not can_channel():
		return
	if selected_threads.size() >= 2:
		selected_threads.pop_front()
	selected_threads.append(thread_type)
	threads_changed.emit(selected_threads.duplicate())


func consume_threads() -> Array[int]:
	var out: Array[int] = selected_threads.duplicate()
	selected_threads.clear()
	threads_changed.emit(selected_threads.duplicate())
	return out


func update_wave_status(wave_idx: int, total: int, remaining: int) -> void:
	current_wave = wave_idx
	total_waves = total
	remaining_enemies = remaining
	wave_changed.emit(current_wave, total_waves, remaining_enemies)


func update_villagers(alive: int, total: int) -> void:
	villagers_alive = alive
	villagers_total = total
	villagers_changed.emit(villagers_alive, villagers_total)
	if not is_game_over and villagers_alive <= 0:
		trigger_game_over(false, "None of the villagers survived the night.")


func update_objective(primary_text: String, secondary_text: String = "") -> void:
	objective_changed.emit(primary_text, secondary_text)


func update_status(status_text: String, color: Color = Color(0.85, 0.88, 0.96, 1.0)) -> void:
	status_changed.emit(status_text, color)


func request_shake(strength: float, duration: float) -> void:
	shake_requested.emit(strength, duration)


func request_shiver(duration: float = 1.0) -> void:
	shiver_requested.emit(duration)


func show_banner(title: String, subtitle: String = "", duration: float = 3.2) -> void:
	banner_requested.emit(title, subtitle, duration)


func trigger_game_over(won: bool, reason: String, custom_title: String = "") -> void:
	if is_game_over:
		return
	is_game_over = true
	player_won = won
	end_reason = reason
	ending_title = custom_title
	is_channelling = false
	selected_threads.clear()
	channelling_changed.emit(false)
	threads_changed.emit(selected_threads.duplicate())
	game_ended.emit(won, reason)


func get_weave_id(t1: int, t2: int) -> String:
	var a: int = mini(t1, t2)
	var b: int = maxi(t1, t2)
	if a == ThreadType.FIRE and b == ThreadType.FIRE:
		return "fireball"
	if a == ThreadType.AIR and b == ThreadType.AIR:
		return "gust"
	if a == ThreadType.EARTH and b == ThreadType.EARTH:
		return "eruption"
	if a == ThreadType.FIRE and b == ThreadType.AIR:
		return "lightning"
	if a == ThreadType.FIRE and b == ThreadType.EARTH:
		return "burning_ground"
	if a == ThreadType.AIR and b == ThreadType.EARTH:
		return "stone_barrier"
	return ""


func get_weave_display_name(weave_id: String) -> String:
	match weave_id:
		"fireball":
			return "Fireball"
		"gust":
			return "Gale Gust"
		"eruption":
			return "Earth Eruption"
		"lightning":
			return "Storm Bolt"
		"burning_ground":
			return "Scorched Earth"
		"stone_barrier":
			return "Stone Wall"
		_:
			return ""


func get_thread_color(thread_type: int) -> Color:
	match thread_type:
		ThreadType.FIRE:
			return Color(1.0, 0.29, 0.18, 1.0)
		ThreadType.AIR:
			return Color(0.56, 0.85, 1.0, 1.0)
		ThreadType.EARTH:
			return Color(0.76, 0.52, 0.27, 1.0)
		_:
			return Color.WHITE


func get_current_level_scene() -> String:
	var entry: Dictionary = LEVELS[clampi(current_level_index, 0, LEVELS.size() - 1)]
	return str(entry.get("scene", "res://scenes/levels/level_1_winternight.tscn"))


func get_current_level_name() -> String:
	var entry: Dictionary = LEVELS[clampi(current_level_index, 0, LEVELS.size() - 1)]
	return str(entry.get("name", "Winternight"))


func has_next_level() -> bool:
	return current_level_index + 1 < LEVELS.size()


func get_next_level_name() -> String:
	if not has_next_level():
		return ""
	var entry: Dictionary = LEVELS[current_level_index + 1]
	return str(entry.get("name", ""))
