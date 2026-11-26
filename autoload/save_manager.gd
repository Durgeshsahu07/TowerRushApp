extends Node
## Stores scores by mode and difficulty, preferences, and the ad cadence in user://.

const Stability = preload("res://scripts/tower_stability.gd")
const DEFAULT_SETTINGS := {&"sound": true, &"music": true, &"vibration": true}
const DEFAULT_PATH := "user://stack_to_space.cfg"

var storage_path := DEFAULT_PATH
var _config := ConfigFile.new()


func _ready() -> void:
	load_profile()


func load_profile() -> void:
	_config.clear()
	var result := _config.load(storage_path)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		push_warning("Could not load Stack to Space profile: %s" % error_string(result))
		_config.clear()


func setting(key: StringName) -> bool:
	return bool(_config.get_value("settings", key, DEFAULT_SETTINGS.get(key, true)))


func set_setting(key: StringName, enabled: bool) -> void:
	if DEFAULT_SETTINGS.has(key):
		_config.set_value("settings", key, enabled)
		_flush()


func difficulty() -> Stability.Level:
	return clampi(int(_config.get_value("settings", "difficulty", Stability.Level.EASY)),
		Stability.Level.EASY, Stability.Level.HARD) as Stability.Level


func set_difficulty(level: Stability.Level) -> void:
	_config.set_value("settings", "difficulty", level)
	_flush()


func best(mode: StringName, date: String = "", level := Stability.Level.EASY) -> int:
	var section := "daily_bests" if mode == &"daily" else "bests"
	return int(_config.get_value(section, _score_key(mode, date, level), 0))


func record_result(mode: StringName, date: String, score: int, level := Stability.Level.EASY) -> Dictionary:
	var old_best := best(mode, date, level)
	var new_best := score > old_best
	if new_best:
		var section := "daily_bests" if mode == &"daily" else "bests"
		_config.set_value(section, _score_key(mode, date, level), score)
	var count := int(_config.get_value("ads", "game_overs", 0)) + 1
	_config.set_value("ads", "game_overs", count)
	_flush()
	return {"best": maxi(old_best, score), "new_best": new_best, "interstitial_due": count % 3 == 0}


func _score_key(mode: StringName, date: String, level: Stability.Level) -> String:
	var key := date if mode == &"daily" else String(mode)
	# Existing saves represent Easy runs and use the unsuffixed keys.
	return key if level == Stability.Level.EASY else "%s_%d" % [key, level]


func _flush() -> void:
	# Write beside the existing profile so a failed write leaves the old one intact.
	var temporary := storage_path + ".tmp"
	var result := _config.save(temporary)
	if result == OK:
		result = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(storage_path))
	if result != OK:
		push_warning("Could not save Stack to Space profile: %s" % error_string(result))
