extends Node2D
## Perfect placement flash and dust from a ground impact.

const LIFE := 0.56

var _age := LIFE
var _center := Vector2.ZERO
var _shade := Color.WHITE
var _dust := false


func clear() -> void:
	_age = LIFE
	queue_redraw()


func burst(center: Vector2, shade: Color) -> void:
	_center = center
	_shade = shade
	_dust = false
	_age = 0.0
	queue_redraw()


func ground_burst(center: Vector2) -> void:
	burst(center, Color("#ded0b4"))
	_dust = true


func _process(delta: float) -> void:
	if _age < LIFE:
		_age += delta
		queue_redraw()


func _draw() -> void:
	if _age >= LIFE:
		return
	var progress := _age / LIFE
	var color := _shade
	color.a = (1.0 - progress) * 0.85
	if _dust:
		for i in 16:
			var spread := float(i) - 7.5
			var rise := (30.0 + float(i % 5) * 19.0) * sqrt(progress)
			var dust_center := _center + Vector2(spread * (9.0 + 40.0 * progress), -rise)
			draw_circle(dust_center, 12.0 + float(i % 4) * 4.0 + progress * 15.0, color, true, -1.0, true)
		return
	draw_arc(_center, 22.0 + 156.0 * progress, 0.0, TAU, 44, color, 4.0, true)
	for i in 12:
		var angle := float(i) * TAU / 12.0
		var radius := (86.0 + float(i % 4) * 30.0) * progress
		draw_circle(_center + Vector2.from_angle(angle) * radius, 5.0 * (1.0 - progress) + 1.0, color)
