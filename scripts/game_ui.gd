extends Control
## Views and feedback only. The controller owns all run state.

signal play_requested(mode: StringName)
signal pause_requested
signal resume_requested
signal retry_requested
signal menu_requested
signal continue_requested
signal setting_changed(key: StringName, enabled: bool)
signal difficulty_changed(level: Stability.Level)
signal hud_inset_changed(inset: float)

const Style = preload("res://scripts/ui_style.gd")
const Hero = preload("res://art/menu_tower.gd")
const Zones = preload("res://scripts/zones.gd")
const Stability = preload("res://scripts/tower_stability.gd")
const VIEW_MARGIN := 58.0
const DIFFICULTY_HINTS := [
	"The top few floors determine balance.",
	"Lower joints stay under load as you climb.",
	"Every joint carries all the floors above it.",
]

var hud_inset := 0.0

var _menu: CenterContainer
var _hud: Control
var _head: PanelContainer
var _settings: Control
var _pause: Control
var _over: Control

var _menu_bests: Array[Label] = []
var _daily_date: Label
var _difficulty := Stability.Level.EASY
var _difficulty_buttons: Array[Button] = []
var _difficulty_hint: Label
var _setting_buttons: Dictionary = {}
var _score: Label
var _height: Label
var _zone: Label
var _combo: Label
var _stability: Label
var _hint: Label
var _banner: PanelContainer
var _banner_label: Label
var _perfect: Label
var _result_score: Label
var _result_best: Label
var _result_zone: Label
var _result_detail: Label
var _new_best: Label
var _continue: Button

var _banner_tween: Tween
var _perfect_tween: Tween
var _best_tween: Tween


func _ready() -> void:
	_build_menu()
	_build_hud()
	_build_settings()
	_build_pause()
	_build_results()
	get_viewport().size_changed.connect(_anchor_hud)
	_anchor_hud()
	show_menu([0, 0, 0], "")


func show_menu(bests: Array, date_text: String, level := Stability.Level.EASY) -> void:
	_hide_views()
	_menu.show()
	_difficulty = level
	for i in _difficulty_buttons.size():
		_difficulty_buttons[i].set_pressed_no_signal(i == level)
	_difficulty_hint.text = DIFFICULTY_HINTS[level]
	for i in _menu_bests.size():
		_menu_bests[i].text = str(bests[i])
	_daily_date.text = "DAILY BEST" if date_text.is_empty() else "DAILY BEST · " + date_text


func show_run(show_hint: bool) -> void:
	_hide_views()
	_hud.show()
	_hint.visible = show_hint


func hide_release_hint() -> void:
	_hint.hide()


func show_paused() -> void:
	_pause.show()


func show_results(score: int, best: int, zone: int, new_best: bool, can_continue: bool, failed_support := -1) -> void:
	_hide_views()
	_result_score.text = str(score)
	_result_best.text = str(best)
	_result_zone.text = Zones.NAMES[zone]
	_result_detail.text = Stability.NAMES[_difficulty] if failed_support < 0 else "%s gave way" % _support_name(failed_support)
	_continue.visible = can_continue
	_continue.disabled = false
	_continue.text = "Continue (watch ad)"
	_over.show()
	_new_best.visible = new_best
	if _best_tween != null:
		_best_tween.kill()
	_new_best.modulate.a = 1.0
	_new_best.scale = Vector2.ONE
	if new_best:
		_new_best.pivot_offset = _new_best.size * 0.5
		_new_best.scale = Vector2.ONE * 0.75
		_new_best.modulate.a = 0.2
		_best_tween = create_tween().set_parallel()
		_best_tween.tween_property(_new_best, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_best_tween.tween_property(_new_best, "modulate:a", 1.0, 0.22)


func set_continue_busy(busy: bool) -> void:
	_continue.disabled = busy
	_continue.text = "Loading…" if busy else "Continue (watch ad)"


func set_setting(key: StringName, enabled: bool) -> void:
	var toggle: CheckButton = _setting_buttons.get(key)
	if toggle != null:
		toggle.set_pressed_no_signal(enabled)


func close_settings() -> bool:
	if not _settings.visible:
		return false
	_settings.hide()
	return true


func update_hud(score: int, combo: int, zone: int) -> void:
	_score.text = str(score)
	var km := Zones.height_km(score)
	_height.text = "%.1f km" % km if km < 100.0 else "%.0f km" % km
	_zone.text = Zones.NAMES[zone]
	_combo.visible = combo > 0
	_combo.text = "%d× PERFECT COMBO" % combo
	_hint.visible = score == 0


func update_stability(load: Stability.JointLoad, collapsing := false) -> void:
	var color := Style.PAPER
	var level: String = Stability.NAMES[_difficulty].to_upper()
	if collapsing:
		_stability.text = "%s GAVE WAY" % _support_name(load.support_floor).to_upper()
		color = Color("#ffc2ad")
	elif _difficulty == Stability.Level.EASY:
		_stability.text = level
	elif load.utilization < Stability.WARNING_LOAD:
		_stability.text = "%s · %d%% STABILITY" % [level, roundi((1.0 - load.utilization) * 100.0)]
	else:
		var direction := "LEFT" if load.direction < 0.0 else "RIGHT"
		_stability.text = "LEAN %s · %s" % [direction, _support_name(load.support_floor).to_upper()]
		color = Color("#ffc2ad") if load.utilization >= Stability.CRITICAL_LOAD else Style.GOLD
	_stability.add_theme_color_override("font_color", color)


func _support_name(floor_number: int) -> String:
	return "Foundation" if floor_number == 0 else "Floor %d" % floor_number


func zone_reached(zone: int) -> void:
	_banner_label.text = "Zone reached: %s%s" % [Zones.NAMES[zone], " 🚀" if zone == 3 else ""]
	_banner.show()
	_banner.modulate.a = 0.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.19)
	_banner_tween.tween_interval(2.2)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.48)
	_banner_tween.tween_callback(_banner.hide)


func perfect_feedback() -> void:
	_perfect.show()
	_perfect.modulate.a = 1.0
	_perfect.pivot_offset = _perfect.size * 0.5
	_perfect.scale = Vector2.ONE * 0.79
	if _perfect_tween != null:
		_perfect_tween.kill()
	_perfect_tween = create_tween()
	_perfect_tween.tween_property(_perfect, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_perfect_tween.tween_property(_perfect, "modulate:a", 0.0, 0.28).set_delay(0.24)
	_perfect_tween.tween_callback(_perfect.hide)


func _hide_views() -> void:
	for view in [_menu, _hud, _settings, _pause, _over, _banner, _perfect]:
		view.hide()


func _build_menu() -> void:
	_menu = CenterContainer.new()
	_full(self, _menu)
	var content := _column(22)
	content.custom_minimum_size.x = 888.0
	_menu.add_child(content)

	var hero := Hero.new()
	hero.custom_minimum_size.y = 270.0
	hero.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_child(hero)

	var title := _column(0)
	content.add_child(title)
	title.add_child(Style.label("STACK TO", 111, Style.PAPER, true))
	title.add_child(Style.label("SPACE", 160, Style.GOLD, true))
	content.add_child(Style.label("Tap to release each floor", 36, Style.PAPER))
	var difficulties := _row(12)
	content.add_child(difficulties)
	var difficulty_group := ButtonGroup.new()
	for i in Stability.NAMES.size():
		var level := i as Stability.Level
		var choice := _button(Stability.NAMES[i], func(): difficulty_changed.emit(level), false, 77.0)
		choice.toggle_mode = true
		choice.button_group = difficulty_group
		choice.add_theme_stylebox_override("pressed", Style.box(Style.GOLD, Style.GOLD, 27, 24, 14))
		choice.add_theme_stylebox_override("hover_pressed", Style.box(Style.GOLD.lightened(0.12), Style.GOLD, 27, 24, 14))
		choice.add_theme_color_override("font_pressed_color", Style.INK)
		choice.add_theme_color_override("font_hover_pressed_color", Style.INK)
		_difficulty_buttons.append(choice)
		difficulties.add_child(choice)
	_difficulty_hint = Style.label("", 26, Style.PAPER)
	content.add_child(_difficulty_hint)
	content.add_child(_button("Play · Journey to Space", func(): play_requested.emit(&"endless"), true, 128.0))

	var modes := _row(20)
	content.add_child(modes)
	modes.add_child(_button("Classic", func(): play_requested.emit(&"classic")))
	modes.add_child(_button("Daily Challenge", func(): play_requested.emit(&"daily")))
	_gap(content, 10.0)

	var card := _panel(content, Style.CARD)
	var bests := _row(18)
	card.add_child(bests)
	for name in ["ENDLESS BEST", "CLASSIC BEST", "DAILY BEST"]:
		var captions := _column(7)
		captions.size_flags_horizontal = SIZE_EXPAND_FILL
		bests.add_child(captions)
		var caption := Style.label(name, 22, Style.MUTED, true)
		captions.add_child(caption)
		if name == "DAILY BEST":
			_daily_date = caption
		var value := Style.label("0", 47, Style.PAPER, true)
		_menu_bests.append(value)
		captions.add_child(value)

	var settings := _button("Settings", func(): _settings.show(), false, 96.0)
	settings.size_flags_horizontal = SIZE_SHRINK_CENTER
	settings.custom_minimum_size.x = 340.0
	content.add_child(settings)


func _build_hud() -> void:
	_hud = Control.new()
	_full(self, _hud)
	_head = _panel(_hud, Style.CARD)
	var stats := _row(30)
	_head.add_child(stats)
	_score = _metric(stats, "FLOORS", "0", 65)
	_height = _metric(stats, "HEIGHT", "0.0 km", 52)
	_zone = _metric(stats, "ZONE", "SKYPORT CITY", 33)
	var pause := _button("II", func(): pause_requested.emit(), false, 90.0)
	pause.tooltip_text = "Pause"
	pause.custom_minimum_size.x = 90.0
	pause.size_flags_horizontal = SIZE_SHRINK_END
	stats.add_child(pause)

	_combo = Style.label("", 30, Style.GOLD, true)
	_hud.add_child(_combo)
	_combo.anchor_right = 1.0
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo.offset_right = -VIEW_MARGIN
	_combo.add_theme_color_override("font_outline_color", Style.INK)
	_combo.add_theme_constant_override("outline_size", 6)
	_stability = Style.label("", 25, Style.PAPER, true)
	_hud.add_child(_stability)
	_stability.anchor_right = 0.5
	_stability.offset_left = VIEW_MARGIN
	_stability.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stability.add_theme_color_override("font_outline_color", Style.INK)
	_stability.add_theme_constant_override("outline_size", 6)

	_banner = _panel(_hud, Style.CARD, Style.MINT)
	_banner_label = Style.label("", 37, Style.MINT, true)
	_banner.add_child(_banner_label)

	_perfect = Style.label("PERFECT", 61, Style.GOLD, true)
	_hud.add_child(_perfect)
	_perfect.anchor_right = 1.0
	_perfect.anchor_top = 0.48
	_perfect.anchor_bottom = 0.48
	_perfect.add_theme_color_override("font_outline_color", Style.INK)
	_perfect.add_theme_constant_override("outline_size", 9)

	_hint = Style.label("TAP TO RELEASE THE FLOOR", 29, Style.PAPER, true)
	_hint.add_theme_color_override("font_outline_color", Style.INK)
	_hint.add_theme_constant_override("outline_size", 7)
	_hud.add_child(_hint)
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.anchor_right = 1.0
	_hint.offset_top = -138.0
	_hint.offset_bottom = -79.0


func _anchor_hud() -> void:
	var extra_top := 0.0
	if OS.has_feature("android"):
		var window_height := maxf(1.0, get_window().size.y)
		extra_top = maxf(0.0, DisplayServer.get_display_safe_area().position.y * size.y / window_height)
	hud_inset = extra_top
	hud_inset_changed.emit(hud_inset)
	var top := 48.0 + extra_top
	_head.anchor_right = 1.0
	_head.offset_left = VIEW_MARGIN
	_head.offset_right = -VIEW_MARGIN
	_head.offset_top = top
	_combo.offset_top = top + 214.0
	_combo.offset_bottom = top + 255.0
	_stability.offset_top = top + 214.0
	_stability.offset_bottom = top + 255.0
	_banner.anchor_right = 1.0
	_banner.offset_left = 95.0
	_banner.offset_right = -95.0
	_banner.offset_top = top + 275.0


func _build_settings() -> void:
	_settings = _modal()
	var content := _modal_card(_settings, "Settings")
	for pair in [[&"sound", "Sound effects"], [&"music", "Music"], [&"vibration", "Vibration"]]:
		var key: StringName = pair[0]
		var toggle := CheckButton.new()
		toggle.text = pair[1]
		toggle.custom_minimum_size.y = 96.0
		toggle.add_theme_font_size_override("font_size", 38)
		toggle.add_theme_color_override("font_color", Style.PAPER)
		toggle.toggled.connect(func(enabled: bool): setting_changed.emit(key, enabled))
		_setting_buttons[key] = toggle
		content.add_child(toggle)
	content.add_child(_button("Done", func(): close_settings(), true))


func _build_pause() -> void:
	_pause = _modal()
	var content := _modal_card(_pause, "Paused")
	content.add_child(_button("Resume", func(): resume_requested.emit(), true))
	content.add_child(_button("Retry", func(): retry_requested.emit()))
	content.add_child(_button("Menu", func(): menu_requested.emit()))


func _build_results() -> void:
	_over = _modal()
	var content := _modal_card(_over, "Game over")
	_result_detail = Style.label("", 34, Style.MUTED, true)
	content.add_child(_result_detail)
	_result_score = Style.label("0", 134, Style.GOLD, true)
	content.add_child(_result_score)
	_new_best = Style.label("NEW BEST!", 40, Style.MINT, true)
	content.add_child(_new_best)
	var stats := _row(35)
	content.add_child(stats)
	_result_best = _metric(stats, "BEST", "0", 42)
	_result_zone = _metric(stats, "ZONE REACHED", "SKYPORT CITY", 38)
	_gap(content, 16.0)
	var choices := _row(18)
	content.add_child(choices)
	choices.add_child(_button("Retry", func(): retry_requested.emit(), true))
	choices.add_child(_button("Menu", func(): menu_requested.emit()))
	_continue = _button("Continue (watch ad)", func(): continue_requested.emit(), false, 97.0)
	content.add_child(_continue)


func _modal() -> Control:
	var layer := Control.new()
	_full(self, layer)
	var scrim := ColorRect.new()
	scrim.color = Color(0.035, 0.039, 0.080, 0.69)
	_full(layer, scrim)
	scrim.mouse_filter = MOUSE_FILTER_STOP
	return layer


func _modal_card(layer: Control, title: String) -> VBoxContainer:
	var center := CenterContainer.new()
	_full(layer, center)
	var panel := _panel(center, Color("#203845"))
	panel.custom_minimum_size.x = 820.0
	var content := _column(20)
	panel.add_child(content)
	content.add_child(Style.label(title, 80, Style.PAPER, true))
	return content


func _metric(parent: Container, caption: String, value: String, font_size: int) -> Label:
	var column := _column(2)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(column)
	column.add_child(Style.label(caption, 24, Style.MUTED, true))
	var label := Style.label(value, font_size, Style.PAPER, true)
	column.add_child(label)
	return label


func _column(spacing: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", spacing)
	return box


func _row(spacing: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", spacing)
	return box


func _panel(parent: Control, color: Color, edge: Color = Style.LINE) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Style.box(color, edge))
	parent.add_child(panel)
	return panel


func _button(value: String, action: Callable, primary := false, height := 112.0) -> Button:
	var button := Style.button(value, primary, height)
	button.pressed.connect(action)
	return button


func _full(parent: Control, child: Control) -> void:
	child.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _gap(parent: Container, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(gap)
