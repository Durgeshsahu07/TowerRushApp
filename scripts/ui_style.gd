extends RefCounted
## Shared type, contrast, and button states for the portrait UI.

const INK := Color("#17313f")
const PAPER := Color("#fff7ed")
const MUTED := Color("#d0e2e4")
const GOLD := Color("#ffda9d")
const MINT := Color("#bcefdc")
const CARD := Color(0.071, 0.122, 0.166, 0.91)
const LINE := Color(0.69, 0.77, 0.96, 0.24)

static var _bold: FontVariation


static func label(value: String, size: int, color: Color = PAPER, bold := false) -> Label:
	var result := Label.new()
	result.text = value
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	if bold:
		result.add_theme_font_override("font", _strong_font())
	return result


static func button(value: String, primary := false, height := 112.0) -> Button:
	var result := Button.new()
	result.text = value
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.custom_minimum_size = Vector2(0.0, height)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.add_theme_font_size_override("font_size", 37)
	result.add_theme_font_override("font", _strong_font())
	var fill := GOLD if primary else CARD
	var fore := INK if primary else PAPER
	var edge := Color("#ffe5c4") if primary else LINE
	result.add_theme_stylebox_override("normal", box(fill, edge, 27, 24, 14))
	result.add_theme_stylebox_override("hover", box(fill.lightened(0.12), edge, 27, 24, 14))
	result.add_theme_stylebox_override("pressed", box(fill.darkened(0.15), edge, 27, 24, 14))
	result.add_theme_stylebox_override("disabled", box(fill.darkened(0.25), LINE, 27, 24, 14))
	result.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, MINT, 27, 24, 14, 4))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		result.add_theme_color_override(state, fore)
	result.add_theme_color_override("font_disabled_color", fore.darkened(0.31))
	return result


static func box(fill: Color, edge: Color = LINE, radius := 30, x_pad := 32, y_pad := 22, border := 2) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = edge
	result.set_border_width_all(border)
	result.set_corner_radius_all(radius)
	result.content_margin_left = x_pad
	result.content_margin_right = x_pad
	result.content_margin_top = y_pad
	result.content_margin_bottom = y_pad
	return result


static func _strong_font() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
	return _bold
