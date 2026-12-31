extends CanvasLayer

@onready var root_control: Control = $RootMargin
@onready var health_bar: ProgressBar = $RootMargin/TopBar/HealthPanel/HealthCol/HealthBar
@onready var health_value_label: Label = $RootMargin/TopBar/HealthPanel/HealthCol/HeaderRow/HealthValue
@onready var wave_label: Label = $RootMargin/TopBar/CenterPanel/CenterRow/WaveLabel
@onready var villagers_label: Label = $RootMargin/TopBar/CenterPanel/CenterRow/VillagersLabel
@onready var status_label: Label = $RootMargin/TopBar/CenterPanel/CenterRow/StatusLabel
@onready var taint_bar: ProgressBar = $RootMargin/TopBar/TaintPanel/TaintCol/TaintBar
@onready var taint_value_label: Label = $RootMargin/TopBar/TaintPanel/TaintCol/HeaderRow/TaintValue
@onready var taint_vignette: ColorRect = $TaintVignette
@onready var shiver_overlay: ColorRect = $ShiverOverlay
@onready var cursor_threads: Control = $CursorThreads
@onready var banner_panel: PanelContainer = $RootMargin/BannerContainer/BannerPanel
@onready var banner_title: Label = $RootMargin/BannerContainer/BannerPanel/BannerCol/BannerTitle
@onready var banner_sub: Label = $RootMargin/BannerContainer/BannerPanel/BannerCol/BannerSub
@onready var controls_hint: Label = $RootMargin/BottomHint/HintPanel/HintLabel
@onready var end_overlay: ColorRect = $EndOverlay
@onready var end_title: Label = $EndOverlay/CenterBox/EndPanel/EndCol/EndTitle
@onready var end_reason: Label = $EndOverlay/CenterBox/EndPanel/EndCol/EndReason
@onready var end_stats: Label = $EndOverlay/CenterBox/EndPanel/EndCol/EndStats
@onready var next_level_btn: Button = $EndOverlay/CenterBox/EndPanel/EndCol/ButtonRow/NextLevelButton
@onready var restart_btn: Button = $EndOverlay/CenterBox/EndPanel/EndCol/ButtonRow/RestartButton
@onready var title_btn: Button = $EndOverlay/CenterBox/EndPanel/EndCol/ButtonRow/TitleButton
@onready var stedding_choice_overlay: ColorRect = $SteddingChoiceOverlay
@onready var stedding_choice_title: Label = $SteddingChoiceOverlay/CenterBox/ChoicePanel/ChoiceCol/ChoiceTitle
@onready var stedding_choice_desc: Label = $SteddingChoiceOverlay/CenterBox/ChoicePanel/ChoiceCol/ChoiceDesc
@onready var enter_stedding_btn: Button = $SteddingChoiceOverlay/CenterBox/ChoicePanel/ChoiceCol/ChoiceRow/EnterSteddingButton
@onready var turn_back_btn: Button = $SteddingChoiceOverlay/CenterBox/ChoicePanel/ChoiceCol/ChoiceRow/TurnBackButton

var _vignette_mat: ShaderMaterial = null
var _banner_timer: float = 0.0
var _shiver_timer: float = 0.0
var _shiver_duration: float = 1.0
var _health_bar_fill: StyleBoxFlat = null
var _taint_bar_fill: StyleBoxFlat = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.theme = UITheme.get_theme()
	end_overlay.theme = UITheme.get_theme()
	stedding_choice_overlay.theme = UITheme.get_theme()

	_style_hud()
	_setup_vignette()

	GameState.health_changed.connect(_on_health_changed)
	GameState.taint_changed.connect(_on_taint_changed)
	GameState.wave_changed.connect(_on_wave_changed)
	GameState.villagers_changed.connect(_on_villagers_changed)
	GameState.objective_changed.connect(_on_objective_changed)
	GameState.status_changed.connect(_on_status_changed)
	GameState.threads_changed.connect(_on_threads_changed)
	GameState.channelling_changed.connect(_on_channelling_changed)
	GameState.banner_requested.connect(_on_banner_requested)
	GameState.shiver_requested.connect(_on_shiver_requested)
	GameState.game_ended.connect(_on_game_ended)
	GameState.stedding_choice_requested.connect(_on_stedding_choice_requested)

	next_level_btn.pressed.connect(_on_next_level_pressed)
	restart_btn.pressed.connect(_on_restart_pressed)
	title_btn.pressed.connect(_on_title_pressed)
	enter_stedding_btn.pressed.connect(_on_enter_stedding_pressed)
	turn_back_btn.pressed.connect(_on_turn_back_pressed)

	end_overlay.visible = false
	stedding_choice_overlay.visible = false
	banner_panel.visible = false
	status_label.visible = false
	shiver_overlay.color = Color(0.75, 0.85, 1.0, 0.0)

	_on_health_changed(GameState.player_health, GameState.MAX_HEALTH)
	_on_taint_changed(GameState.taint)
	if GameState.current_level_index == 0:
		_on_wave_changed(GameState.current_wave, GameState.total_waves, GameState.remaining_enemies)
		_on_villagers_changed(GameState.villagers_alive, GameState.villagers_total)


func _style_hud() -> void:
	var bold := UITheme.get_bold_font()
	wave_label.add_theme_font_override("font", bold)
	wave_label.add_theme_font_size_override("font_size", 19)
	villagers_label.add_theme_font_size_override("font_size", 16)
	villagers_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.58, 1.0))

	status_label.add_theme_font_override("font", bold)
	status_label.add_theme_font_size_override("font_size", 14)

	health_value_label.add_theme_font_override("font", bold)
	health_value_label.add_theme_font_size_override("font_size", 18)

	taint_value_label.add_theme_font_override("font", bold)
	taint_value_label.add_theme_font_size_override("font_size", 18)

	banner_title.add_theme_font_override("font", bold)
	banner_title.add_theme_font_size_override("font_size", 28)
	banner_title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.58, 1.0))
	banner_sub.add_theme_font_size_override("font_size", 16)

	end_title.add_theme_font_override("font", bold)
	end_title.add_theme_font_size_override("font_size", 40)
	end_reason.add_theme_font_size_override("font_size", 19)
	end_stats.add_theme_font_size_override("font_size", 16)
	end_stats.add_theme_color_override("font_color", Color(0.78, 0.82, 0.92, 1.0))

	stedding_choice_title.add_theme_font_override("font", bold)
	stedding_choice_title.add_theme_font_size_override("font_size", 34)
	stedding_choice_title.add_theme_color_override("font_color", Color(0.78, 0.95, 0.82, 1.0))
	stedding_choice_desc.add_theme_font_size_override("font_size", 18)

	controls_hint.add_theme_font_size_override("font_size", 14)
	controls_hint.add_theme_color_override("font_color", Color(0.84, 0.87, 0.94, 0.92))

	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.06, 0.04, 0.06, 0.95)
	hp_bg.border_color = Color(0.54, 0.28, 0.30, 0.85)
	hp_bg.set_border_width_all(2)
	hp_bg.set_corner_radius_all(4)
	health_bar.add_theme_stylebox_override("background", hp_bg)

	_health_bar_fill = StyleBoxFlat.new()
	_health_bar_fill.bg_color = Color(0.78, 0.20, 0.22, 1.0)
	_health_bar_fill.set_corner_radius_all(3)
	health_bar.add_theme_stylebox_override("fill", _health_bar_fill)

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.05, 0.09, 0.95)
	bg.border_color = Color(0.35, 0.28, 0.45, 0.85)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(4)
	taint_bar.add_theme_stylebox_override("background", bg)

	_taint_bar_fill = StyleBoxFlat.new()
	_taint_bar_fill.bg_color = Color(0.38, 0.16, 0.54, 1.0)
	_taint_bar_fill.set_corner_radius_all(3)
	taint_bar.add_theme_stylebox_override("fill", _taint_bar_fill)


func _setup_vignette() -> void:
	var sh: Shader = load("res://assets/shaders/taint_vignette.gdshader")
	if sh:
		_vignette_mat = ShaderMaterial.new()
		_vignette_mat.shader = sh
		_vignette_mat.set_shader_parameter("taint_intensity", 0.0)
		taint_vignette.material = _vignette_mat


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.45:
			banner_panel.modulate.a = clampf(_banner_timer / 0.45, 0.0, 1.0)
		if _banner_timer <= 0.0:
			banner_panel.visible = false

	if _shiver_timer > 0.0:
		_shiver_timer = maxf(0.0, _shiver_timer - delta)
		var pulse: float = sin(_shiver_timer * 42.0) * 0.5 + 0.5
		var frac: float = clampf(_shiver_timer / maxf(_shiver_duration, 0.01), 0.0, 1.0)
		shiver_overlay.color = Color(0.74, 0.86, 1.0, (0.05 + 0.13 * pulse) * frac)
	else:
		shiver_overlay.color = Color(0.74, 0.86, 1.0, 0.0)

	cursor_threads.queue_redraw()


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = float(maximum)
	health_bar.value = float(current)
	health_value_label.text = "%d / %d" % [current, maximum]
	var ratio: float = float(current) / maxf(float(maximum), 1.0)
	if _health_bar_fill:
		if ratio > 0.60:
			_health_bar_fill.bg_color = Color(0.76, 0.20, 0.24, 1.0)
			health_value_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.86, 1.0))
		elif ratio > 0.30:
			_health_bar_fill.bg_color = Color(0.86, 0.46, 0.16, 1.0)
			health_value_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.52, 1.0))
		else:
			_health_bar_fill.bg_color = Color(0.94, 0.14, 0.16, 1.0)
			health_value_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.40, 1.0))


func _on_taint_changed(taint: float) -> void:
	taint_bar.value = taint
	taint_value_label.text = "%d%%" % int(round(taint))
	if _taint_bar_fill:
		if taint >= 75.0:
			_taint_bar_fill.bg_color = Color(0.55, 0.10, 0.36, 1.0)
		elif taint >= 50.0:
			_taint_bar_fill.bg_color = Color(0.42, 0.12, 0.48, 1.0)
		elif taint >= 25.0:
			_taint_bar_fill.bg_color = Color(0.32, 0.14, 0.46, 1.0)
		else:
			_taint_bar_fill.bg_color = Color(0.24, 0.18, 0.40, 1.0)

	if _vignette_mat:
		var intensity: float = 0.0
		if taint >= 25.0:
			intensity = clampf((taint - 25.0) / 75.0, 0.15, 1.0)
		_vignette_mat.set_shader_parameter("taint_intensity", intensity)


func _on_wave_changed(wave_idx: int, total: int, remaining: int) -> void:
	if wave_idx <= 0:
		wave_label.text = "Winternight — Preparing"
	else:
		wave_label.text = "Wave %d / %d  •  %d Left" % [wave_idx, total, remaining]


func _on_villagers_changed(alive: int, total: int) -> void:
	villagers_label.text = "Villagers: %d / %d" % [alive, total]
	villagers_label.visible = true


func _on_objective_changed(primary_text: String, secondary_text: String) -> void:
	wave_label.text = primary_text
	villagers_label.text = secondary_text
	villagers_label.visible = not secondary_text.is_empty()


func _on_status_changed(status_text: String, color: Color) -> void:
	status_label.text = status_text
	status_label.visible = not status_text.is_empty()
	status_label.add_theme_color_override("font_color", color)


func _on_threads_changed(_threads: Array[int]) -> void:
	cursor_threads.queue_redraw()


func _on_channelling_changed(_active: bool) -> void:
	cursor_threads.queue_redraw()


func _on_banner_requested(title: String, subtitle: String, duration: float) -> void:
	banner_title.text = title
	banner_sub.text = subtitle
	banner_sub.visible = not subtitle.is_empty()
	banner_panel.modulate.a = 1.0
	banner_panel.visible = true
	_banner_timer = duration


func _on_shiver_requested(duration: float) -> void:
	_shiver_duration = maxf(duration, 0.2)
	_shiver_timer = _shiver_duration


func _on_stedding_choice_requested() -> void:
	stedding_choice_overlay.visible = true
	get_tree().paused = true


func _on_enter_stedding_pressed() -> void:
	stedding_choice_overlay.visible = false
	get_tree().paused = false
	GameState.stedding_choice_made.emit(true)


func _on_turn_back_pressed() -> void:
	stedding_choice_overlay.visible = false
	get_tree().paused = false
	GameState.stedding_choice_made.emit(false)


func _on_game_ended(won: bool, reason: String) -> void:
	stedding_choice_overlay.visible = false
	end_overlay.visible = true
	if won:
		end_title.text = GameState.ending_title if not GameState.ending_title.is_empty() else "Dawn Breaks"
		end_title.add_theme_color_override("font_color", Color(0.98, 0.85, 0.48, 1.0))
	else:
		end_title.text = GameState.ending_title if not GameState.ending_title.is_empty() else "Lost to the Night"
		end_title.add_theme_color_override("font_color", Color(0.92, 0.34, 0.32, 1.0))

	end_reason.text = reason
	var mins: int = int(GameState.elapsed_time) / 60
	var secs: int = int(GameState.elapsed_time) % 60
	end_stats.text = "Difficulty: %s   •   Time: %d:%02d   •   Foes Slain: %d   •   Weaves Cast: %d   •   Taint: %d%%" % [
		GameState.get_difficulty_name(), mins, secs, GameState.enemies_slain, GameState.weaves_cast, int(round(GameState.taint))
	]

	var show_next: bool = won and GameState.has_next_level()
	next_level_btn.visible = show_next
	if show_next:
		next_level_btn.text = "Continue to %s" % GameState.get_next_level_name()
	restart_btn.text = "Replay Level" if won else "Try Again"


func _on_next_level_pressed() -> void:
	get_tree().paused = false
	GameState.prepare_level_transition(GameState.current_level_index + 1, true)
	get_tree().change_scene_to_file(GameState.get_current_level_scene())


func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(GameState.get_current_level_scene())


func _on_title_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
