extends Node
## Current run. Retrying starts a fresh run and reads the current UTC date.

const Zones = preload("res://scripts/zones.gd")
const Stability = preload("res://scripts/tower_stability.gd")
const ENDLESS: StringName = &"endless"
const CLASSIC: StringName = &"classic"
const DAILY: StringName = &"daily"

var mode := ENDLESS
var daily_date := ""
var score := 0
var combo := 0
var zone := 0
var difficulty := Stability.Level.EASY


func begin(selected_mode: StringName, date: String, selected_difficulty := Stability.Level.EASY) -> void:
	mode = selected_mode
	difficulty = selected_difficulty
	daily_date = date
	score = 0
	combo = 0
	zone = 0


func update_stack(placed: int, streak: int) -> bool:
	score = placed
	combo = streak
	var next_zone := 0 if mode == CLASSIC else Zones.at_score(score)
	var changed := next_zone != zone
	zone = next_zone
	return changed


func daily_seed(date: String) -> int:
	# YYYYMMDD is stable across locales, devices and sessions.
	return date.replace("-", "").to_int()
