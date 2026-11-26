extends Control

const Floors = preload("res://art/floor_art.gd")


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.54)
	var gold := Color("#ffe0a3")
	for track in 2:
		var orbit := PackedVector2Array()
		for step in 65:
			var angle := float(step) * TAU / 64.0
			var point := Vector2(cos(angle) * (206.0 + track * 55.0), sin(angle) * (74.0 + track * 28.0)).rotated(-0.24)
			orbit.append(center + point)
		draw_polyline(orbit, Color(1.0, 0.91, 0.75, 0.45 - track * 0.14), 2.0, true)
	for i in 3:
		var side := 79.0
		var floor_rect := Rect2(center + Vector2(-side * 0.5 + i * 8.0, 32.0 - i * side), Vector2.ONE * side)
		Floors.paint(self, floor_rect, i)
	_spark(center + Vector2(164, -85), 19.0, gold)
	_spark(center + Vector2(-175, 30), 11.0, gold)
	_spark(center + Vector2(198, 39), 8.0, Color("#d5f9f0"))


func _spark(center: Vector2, radius: float, shade: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius * 0.22, -radius * 0.22),
		center + Vector2(radius, 0), center + Vector2(radius * 0.22, radius * 0.22),
		center + Vector2(0, radius), center + Vector2(-radius * 0.22, radius * 0.22),
		center + Vector2(-radius, 0), center + Vector2(-radius * 0.22, -radius * 0.22),
	]), shade)
