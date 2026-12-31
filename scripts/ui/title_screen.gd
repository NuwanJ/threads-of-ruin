extends Control

@onready var title_label: Label = $Margin/VBox/HeaderCol/TitleLabel
@onready var subtitle_label: Label = $Margin/VBox/HeaderCol/SubtitleLabel
@onready var controls_label: RichTextLabel = $Margin/VBox/ContentCol/InfoPanel/InfoCol/ControlsRich
@onready var diff_heading: Label = $Margin/VBox/ContentCol/DifficultyPanel/DiffCol/DiffRow/DiffHeading
@onready var diff_desc: Label = $Margin/VBox/ContentCol/DifficultyPanel/DiffCol/DiffDesc

@onready var difficulty_buttons: Array[Button] = [
	$Margin/VBox/ContentCol/DifficultyPanel/DiffCol/DiffRow/SoldierButton,
	$Margin/VBox/ContentCol/DifficultyPanel/DiffCol/DiffRow/DedicatedButton,
	$Margin/VBox/ContentCol/DifficultyPanel/DiffCol/DiffRow/AshwardenButton,
]

@onready var mission_cards: Array[PanelContainer] = [
	$Margin/VBox/ContentCol/MissionsRow/Mission1Card,
	$Margin/VBox/ContentCol/MissionsRow/Mission2Card,
	$Margin/VBox/ContentCol/MissionsRow/Mission3Card,
]

@onready var mission_buttons: Array[Button] = [
	$Margin/VBox/ContentCol/MissionsRow/Mission1Card/Mission1Col/PlayButton,
	$Margin/VBox/ContentCol/MissionsRow/Mission2Card/Mission2Col/PlayButton,
	$Margin/VBox/ContentCol/MissionsRow/Mission3Card/Mission3Col/PlayButton,
]

var _diff_active_style: StyleBoxFlat = null
var _diff_inactive_style: StyleBoxFlat = null
var _diff_hover_style: StyleBoxFlat = null


func _ready() -> void:
	theme = UITheme.get_theme()
	var bold := UITheme.get_bold_font()

	title_label.add_theme_font_override("font", bold)
	title_label.add_theme_font_size_override("font_size", 46)
	title_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72, 1.0))

	subtitle_label.add_theme_font_override("font", bold)
	subtitle_label.add_theme_font_size_override("font_size", 18)
	subtitle_label.add_theme_color_override("font_color", Color(0.68, 0.78, 0.94, 1.0))

	diff_heading.add_theme_font_override("font", bold)
	diff_heading.add_theme_font_size_override("font_size", 15)
	diff_heading.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66, 1.0))

	diff_desc.add_theme_font_size_override("font_size", 14)
	diff_desc.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.95))

	_build_difficulty_styles()
	for i in range(difficulty_buttons.size()):
		var btn: Button = difficulty_buttons[i]
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_on_difficulty_pressed.bind(i))
	_refresh_difficulty_ui()

	for i in range(mission_cards.size()):
		var card: PanelContainer = mission_cards[i]
		var col: VBoxContainer = card.get_child(0) as VBoxContainer
		var tag_lbl: Label = col.get_node("TagLabel") as Label
		var name_lbl: Label = col.get_node("NameLabel") as Label
		var desc_lbl: Label = col.get_node("DescLabel") as Label
		var btn: Button = mission_buttons[i]

		tag_lbl.add_theme_font_override("font", bold)
		tag_lbl.add_theme_font_size_override("font_size", 13)
		tag_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.94, 0.95))

		name_lbl.add_theme_font_override("font", bold)
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72, 1.0))

		desc_lbl.add_theme_font_size_override("font_size", 15)
		desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.90, 0.95, 0.95))

		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(_on_mission_pressed.bind(i))

	controls_label.add_theme_font_size_override("normal_font_size", 14)
	controls_label.add_theme_font_size_override("bold_font_size", 14)
	controls_label.add_theme_font_size_override("italics_font_size", 14)
	controls_label.text = (
		"[b]Controls:[/b]  [b]WASD[/b] Move  •  [b]Mouse[/b] Aim  •  [b]Right Click[/b] Quarterstaff Strike (no Taint)\n"
		+ "[b]Space / Shift[/b] Toggle Channelling (reveals foes in darkness)  •  Press two threads ([color=#ff5c42][b]1 / Q Fire[/b][/color], [color=#8fd8ff][b]2 / E Air[/b][/color], [color=#d49552][b]3 / R Earth[/b][/color]) + [b]Left Click[/b] to cast.\n"
		+ "[b]Weaves:[/b]  Fire+Fire [i]Fireball[/i]  •  Air+Air [i]Gust[/i]  •  Earth+Earth [i]Eruption[/i]  •  Fire+Air [i]Lightning[/i]  •  Fire+Earth [i]Burning Ground[/i]  •  Air+Earth [i]Stone Barrier[/i]"
	)

	if not mission_buttons.is_empty():
		mission_buttons[0].grab_focus()


func _build_difficulty_styles() -> void:
	_diff_inactive_style = StyleBoxFlat.new()
	_diff_inactive_style.bg_color = Color(0.08, 0.10, 0.17, 0.88)
	_diff_inactive_style.border_color = Color(0.36, 0.42, 0.56, 0.72)
	_diff_inactive_style.set_border_width_all(2)
	_diff_inactive_style.set_corner_radius_all(6)
	_diff_inactive_style.content_margin_left = 14
	_diff_inactive_style.content_margin_right = 14
	_diff_inactive_style.content_margin_top = 6
	_diff_inactive_style.content_margin_bottom = 6

	_diff_hover_style = _diff_inactive_style.duplicate()
	_diff_hover_style.bg_color = Color(0.14, 0.18, 0.28, 0.94)
	_diff_hover_style.border_color = Color(0.76, 0.62, 0.36, 0.92)

	_diff_active_style = _diff_inactive_style.duplicate()
	_diff_active_style.bg_color = Color(0.24, 0.18, 0.12, 0.98)
	_diff_active_style.border_color = Color(0.98, 0.80, 0.42, 1.0)
	_diff_active_style.set_border_width_all(2)


func _on_difficulty_pressed(diff_idx: int) -> void:
	GameState.set_difficulty(diff_idx)
	AudioManager.play_sfx("thread_select", -5.0, 0.06)
	_refresh_difficulty_ui()


func _refresh_difficulty_ui() -> void:
	for i in range(difficulty_buttons.size()):
		var btn: Button = difficulty_buttons[i]
		var is_selected: bool = (i == GameState.difficulty)
		if is_selected:
			btn.add_theme_stylebox_override("normal", _diff_active_style)
			btn.add_theme_stylebox_override("hover", _diff_active_style)
			btn.add_theme_stylebox_override("pressed", _diff_active_style)
			btn.add_theme_stylebox_override("focus", _diff_active_style)
			btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76, 1.0))
		else:
			btn.add_theme_stylebox_override("normal", _diff_inactive_style)
			btn.add_theme_stylebox_override("hover", _diff_hover_style)
			btn.add_theme_stylebox_override("pressed", _diff_active_style)
			btn.add_theme_stylebox_override("focus", _diff_hover_style)
			btn.add_theme_color_override("font_color", Color(0.76, 0.80, 0.90, 0.92))

	var cfg: Dictionary = GameState.get_difficulty_config()
	diff_desc.text = str(cfg.get("summary", ""))


func _on_mission_pressed(level_idx: int) -> void:
	GameState.start_mission(level_idx)
	get_tree().change_scene_to_file(GameState.get_current_level_scene())
