extends Node

var _bgm_player: AudioStreamPlayer
var _roar_player: AudioStreamPlayer
var _whispers_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _audio_started: bool = false
var _current_bgm_path: String = ""
var _roar_target_db: float = -48.0
var _whispers_target_db: float = -48.0
var _roar_active: bool = false
var _whispers_level: float = 0.0

const SFX_NAMES: Array[String] = [
	"staff_swing", "staff_hit", "thread_select",
	"fireball_cast", "fireball_boom", "gust", "eruption",
	"lightning_charge", "lightning_strike", "burn_cast", "stone_rise",
	"enemy_hit", "enemy_death", "enemy_attack",
	"player_hurt", "villager_hurt", "illusion_vanish", "wave_horn",
	"shadow_step", "link_sever", "red_sister_chill", "red_sister_bind", "stedding_chime",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_current_bgm_path = "res://assets/audio/bgm_winternight.mp3"
	_bgm_player = _create_loop_player(_current_bgm_path, -9.0)
	_roar_player = _create_loop_player("res://assets/audio/source_roar.mp3", -48.0)
	_whispers_player = _create_loop_player("res://assets/audio/taint_whispers.mp3", -48.0)

	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)

	for sfx_name in SFX_NAMES:
		var path := "res://assets/audio/sfx/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			_sfx_cache[sfx_name] = load(path)

	GameState.channelling_changed.connect(_on_channelling_changed)
	GameState.taint_changed.connect(_on_taint_changed)
	call_deferred("_start_ambience_deferred")


func play_bgm(res_path: String) -> void:
	if res_path == _current_bgm_path:
		return
	if not ResourceLoader.exists(res_path):
		return
	_current_bgm_path = res_path
	var stream: AudioStream = load(res_path)
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	if _bgm_player:
		_bgm_player.stop()
		_bgm_player.stream = stream
		if _audio_started:
			_bgm_player.play()


func _create_loop_player(res_path: String, initial_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Master"
	p.autoplay = false
	p.volume_db = initial_db
	if ResourceLoader.exists(res_path):
		var stream: AudioStream = load(res_path)
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		p.stream = stream
	add_child(p)
	return p


func _start_ambience_deferred() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_ensure_loops_playing()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed():
			_ensure_loops_playing()


func _ensure_loops_playing() -> void:
	if _bgm_player and _bgm_player.stream and not _bgm_player.playing:
		_bgm_player.play()
	if _roar_player and _roar_player.stream and not _roar_player.playing:
		_roar_player.play()
	if _whispers_player and _whispers_player.stream and not _whispers_player.playing:
		_whispers_player.play()
	_audio_started = true


func _on_channelling_changed(active: bool) -> void:
	_roar_active = active
	_roar_target_db = -5.5 if active else -48.0


func _on_taint_changed(taint: float) -> void:
	if taint < 25.0:
		_whispers_level = 0.0
		_whispers_target_db = -48.0
	else:
		_whispers_level = clampf((taint - 25.0) / 75.0, 0.0, 1.0)
		_whispers_target_db = lerpf(-18.0, -5.0, _whispers_level)


func _process(delta: float) -> void:
	if _roar_player:
		var speed: float = 10.0 if _roar_active else 6.0
		_roar_player.volume_db = lerpf(_roar_player.volume_db, _roar_target_db, clampf(delta * speed, 0.0, 1.0))
	if _whispers_player:
		_whispers_player.volume_db = lerpf(_whispers_player.volume_db, _whispers_target_db, clampf(delta * 3.0, 0.0, 1.0))


func play_sfx(sfx_name: String, volume_db: float = -3.0, pitch_jitter: float = 0.08) -> void:
	if not _sfx_cache.has(sfx_name):
		return
	var stream: AudioStream = _sfx_cache[sfx_name]
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.play()
			return
	var fallback := _sfx_pool[0]
	fallback.stream = stream
	fallback.volume_db = volume_db
	fallback.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	fallback.play()
