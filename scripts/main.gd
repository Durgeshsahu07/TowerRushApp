extends Node
## Connects the world, interface, local profile, and platform hooks.

enum View { MENU, RUN, PAUSE, OVER }

const Stability = preload("res://scripts/tower_stability.gd")

var view := View.MENU
var _preferred_difficulty := Stability.Level.EASY
var _continued := false
var _reward_pending := false
var _run_id := 0

@onready var stack = $Stack
@onready var scenery = $Background/Scenery
@onready var ui = $Interface/GameUI


func _ready() -> void:
	ui.play_requested.connect(start_run)
	ui.pause_requested.connect(pause_run)
	ui.resume_requested.connect(resume_run)
	ui.retry_requested.connect(func(): start_run(GameState.mode))
	ui.menu_requested.connect(show_menu)
	ui.continue_requested.connect(continue_run)
	ui.setting_changed.connect(_change_setting)
	ui.difficulty_changed.connect(_change_difficulty)
	ui.hud_inset_changed.connect(func(inset: float): stack.rail_safe_top = inset)
	stack.rail_safe_top = ui.hud_inset
	stack.placed.connect(_on_placed)
	stack.impacted.connect(_on_impact)
	stack.missed.connect(_on_missed)
	stack.ground_shot_started.connect(func(): scenery.set_height(0, false))
	stack.structure_overloaded.connect(func(load: Stability.JointLoad): ui.update_stability(load, true))
	_preferred_difficulty = SaveManager.difficulty()
	for key in SaveManager.DEFAULT_SETTINGS:
		ui.set_setting(key, SaveManager.setting(key))
	_apply_audio_settings()
	show_menu()


func show_menu() -> void:
	view = View.MENU
	_run_id += 1
	_reward_pending = false
	stack.active = false
	stack.hide()
	stack.process_mode = PROCESS_MODE_DISABLED
	scenery.set_process(true)
	scenery.set_height(0, false, true)
	_show_menu_scores()


func _show_menu_scores() -> void:
	var today := Time.get_date_string_from_system(true)
	var bests := [
		SaveManager.best(GameState.ENDLESS, "", _preferred_difficulty),
		SaveManager.best(GameState.CLASSIC, "", _preferred_difficulty),
		SaveManager.best(GameState.DAILY, today, _preferred_difficulty),
	]
	ui.show_menu(bests, today.substr(5), _preferred_difficulty)


func _change_difficulty(level: Stability.Level) -> void:
	_preferred_difficulty = level
	SaveManager.set_difficulty(level)
	_show_menu_scores()


func start_run(selected_mode: StringName) -> void:
	view = View.RUN
	_run_id += 1
	_continued = false
	_reward_pending = false
	GameState.begin(selected_mode, Time.get_date_string_from_system(true), _preferred_difficulty)
	stack.process_mode = PROCESS_MODE_INHERIT
	stack.show()
	stack.reset_run(selected_mode == GameState.DAILY, GameState.daily_seed(GameState.daily_date), GameState.difficulty)
	scenery.set_process(true)
	scenery.set_height(0, selected_mode == GameState.CLASSIC, true)
	ui.show_run(true)
	ui.update_stability(stack.structural_load)
	ui.update_hud(0, 0, 0)
	ui.zone_reached(0)


func pause_run() -> void:
	if view != View.RUN:
		return
	view = View.PAUSE
	stack.process_mode = PROCESS_MODE_DISABLED
	scenery.set_process(false)
	ui.show_paused()


func resume_run() -> void:
	if view != View.PAUSE:
		return
	view = View.RUN
	stack.process_mode = PROCESS_MODE_INHERIT
	scenery.set_process(true)
	ui.show_run(GameState.score == 0 and stack.can_accept_tap())


func continue_run() -> void:
	if view != View.OVER or _continued or _reward_pending:
		return
	_reward_pending = true
	ui.set_continue_busy(true)
	var current_run := _run_id
	AdsManager.show_rewarded(func(rewarded: bool): _finish_continue(rewarded, current_run))


func _finish_continue(rewarded: bool, current_run: int) -> void:
	if current_run != _run_id or view != View.OVER:
		return
	_reward_pending = false
	ui.set_continue_busy(false)
	if not rewarded:
		return
	_continued = true
	view = View.RUN
	stack.resume_after_miss()
	scenery.set_height(GameState.score, GameState.mode == GameState.CLASSIC, true)
	ui.show_run(GameState.score == 0 and stack.can_accept_tap())
	ui.update_hud(GameState.score, 0, GameState.zone)
	ui.update_stability(stack.structural_load)


func _on_placed(perfect: bool) -> void:
	var entered_zone := GameState.update_stack(stack.score, stack.combo)
	scenery.set_height(GameState.score, GameState.mode == GameState.CLASSIC)
	ui.update_hud(GameState.score, GameState.combo, GameState.zone)
	ui.update_stability(stack.structural_load)
	if entered_zone:
		ui.zone_reached(GameState.zone)
	if perfect:
		ui.perfect_feedback()
		AudioManager.play_effect(&"perfect", GameState.combo)
		_vibrate(18)


func _on_impact() -> void:
	AudioManager.play_effect(&"land")
	_vibrate(11)


func _on_missed() -> void:
	view = View.OVER
	GameState.update_stack(stack.score, 0)
	var result := SaveManager.record_result(GameState.mode, GameState.daily_date, GameState.score, GameState.difficulty)
	AudioManager.play_effect(&"game_over")
	_vibrate(62)
	ui.show_results(GameState.score, result.best, GameState.zone, result.new_best, not _continued, stack.failure_support_floor)
	if result.interstitial_due:
		AdsManager.show_interstitial()


func _change_setting(key: StringName, enabled: bool) -> void:
	SaveManager.set_setting(key, enabled)
	_apply_audio_settings()


func _apply_audio_settings() -> void:
	AudioManager.configure(SaveManager.setting(&"sound"), SaveManager.setting(&"music"))


func _vibrate(duration: int) -> void:
	if not SaveManager.setting(&"vibration"):
		return
	if OS.has_feature("android"):
		Input.vibrate_handheld(duration)
	elif OS.has_feature("web"):
		# The packaged Android view and Expo Go each expose their own haptics bridge.
		JavaScriptBridge.eval("""
			if (window.TowerrushAndroid) window.TowerrushAndroid.vibrate(%d);
			else if (window.ReactNativeWebView) window.ReactNativeWebView.postMessage("vibrate:%d");
			else if (navigator.vibrate) navigator.vibrate(%d);
		""" % [duration, duration, duration], true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		pause_run()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if not ui.close_settings():
			match view:
				View.RUN: pause_run()
				View.PAUSE: resume_run()
				View.OVER: show_menu()
		get_viewport().set_input_as_handled()
	elif view == View.RUN:
		# Android touches reach GUI buttons and the playfield through mouse emulation.
		var clicked: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
		var space: bool = event is InputEventKey and event.keycode == KEY_SPACE and event.pressed and not event.echo
		if (clicked or space) and stack.can_accept_tap():
			get_viewport().set_input_as_handled()
			AudioManager.play_effect(&"tap")
			stack.drop()
			ui.hide_release_hint()
