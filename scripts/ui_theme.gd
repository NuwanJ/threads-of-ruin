class_name UITheme
extends RefCounted

static var _cached_theme: Theme = null
static var _bold_font: FontVariation = null
static var _regular_font: FontVariation = null


static func get_bold_font() -> FontVariation:
	if _bold_font == null:
		_bold_font = _make_font("res://assets/fonts/Spectral-Bold.ttf")
	return _bold_font


static func get_regular_font() -> FontVariation:
	if _regular_font == null:
		_regular_font = _make_font("res://assets/fonts/Spectral-Regular.ttf")
	return _regular_font


static func _make_font(ttf_path: String) -> FontVariation:
	var fv := FontVariation.new()
	if ResourceLoader.exists(ttf_path):
		fv.base_font = load(ttf_path)
	var fallbacks: Array[Font] = []
	if ResourceLoader.exists("res://assets/fonts/NotoSansSymbols2-Regular.ttf"):
		fallbacks.append(load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"))
	if ResourceLoader.exists("res://assets/fonts/NotoEmoji-Regular.ttf"):
		fallbacks.append(load("res://assets/fonts/NotoEmoji-Regular.ttf"))
	fv.fallbacks = fallbacks
	return fv


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t := Theme.new()
	var reg := get_regular_font()
	var bold := get_bold_font()
	t.default_font = reg
	t.default_font_size = 17

	# Panel surface: dark indigo slate with subtle warm iron border
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.06, 0.08, 0.14, 0.88)
	panel.border_color = Color(0.42, 0.48, 0.62, 0.65)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 14
	panel.content_margin_right = 14
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	panel.shadow_size = 6
	t.set_stylebox("panel", "PanelContainer", panel)

	# Button states
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.11, 0.14, 0.22, 0.94)
	btn_normal.border_color = Color(0.72, 0.56, 0.32, 0.85)
	btn_normal.set_border_width_all(2)
	btn_normal.set_corner_radius_all(6)
	btn_normal.content_margin_left = 20
	btn_normal.content_margin_right = 20
	btn_normal.content_margin_top = 10
	btn_normal.content_margin_bottom = 10

	var btn_hover := btn_normal.duplicate()
	btn_hover.bg_color = Color(0.18, 0.22, 0.34, 0.96)
	btn_hover.border_color = Color(0.96, 0.78, 0.46, 1.0)

	var btn_pressed := btn_normal.duplicate()
	btn_pressed.bg_color = Color(0.08, 0.10, 0.16, 0.98)
	btn_pressed.border_color = Color(0.85, 0.65, 0.35, 1.0)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_font("font", "Button", bold)
	t.set_font_size("font_size", "Button", 20)
	t.set_color("font_color", "Button", Color(0.95, 0.91, 0.82, 1.0))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.86, 1.0))

	# Label defaults
	t.set_font("font", "Label", reg)
	t.set_color("font_color", "Label", Color(0.90, 0.91, 0.95, 1.0))
	t.set_color("font_outline_color", "Label", Color(0.02, 0.03, 0.06, 0.9))
	t.set_constant("outline_size", "Label", 3)

	# RichTextLabel bold font
	t.set_font("normal_font", "RichTextLabel", reg)
	t.set_font("bold_font", "RichTextLabel", bold)

	_cached_theme = t
	return t
