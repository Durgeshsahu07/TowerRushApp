extends RefCounted
## Shape-based solar system art. Replace individual methods to use sprites.

const PLANET_TINT := [Color("#d97965"), Color("#c9987e"), Color("#e1b980"), Color("#87c9c9"), Color("#6489d8")]
const PLANET_RADIUS := [94.0, 184.0, 127.0, 111.0, 106.0]

static func earth(canvas: CanvasItem, center: Vector2, opacity: float) -> void:
	for i in range(4, 0, -1):
		canvas.draw_circle(center, 935.0 + i * 25.0, Color(0.39, 0.80, 0.98, opacity * 0.09), true, -1.0, true)
	canvas.draw_circle(center, 934.0, Color(0.38, 0.74, 0.91, opacity), true, -1.0, true)
	canvas.draw_circle(center + Vector2(0, 16), 930.0, Color(0.13, 0.39, 0.68, opacity), true, -1.0, true)
	for i in 4:
		var land := center + Vector2(-360.0 + i * 225.0, -782.0 + sin(i * 2.1) * 38.0)
		canvas.draw_colored_polygon(PackedVector2Array([land + Vector2(-70, -8), land + Vector2(-26, -48), land + Vector2(65, -33), land + Vector2(112, 24), land + Vector2(26, 62), land + Vector2(-48, 38)]), Color(0.30, 0.61, 0.59, opacity * 0.84))
	canvas.draw_arc(center, 865.0, 4.15, 5.29, 48, Color(0.78, 0.90, 0.96, opacity * 0.53), 9.0, true)


static func moon(canvas: CanvasItem, center: Vector2, opacity: float) -> void:
	canvas.draw_circle(center, 120.0, Color(0.72, 0.77, 0.88, opacity * 0.9), true, -1.0, true)
	for i in 9:
		var point := Vector2.from_angle(float(i) * 2.4) * (21.0 + i * 9.0)
		canvas.draw_circle(center + point, 11.0 + (i % 4) * 5.0, Color(0.37, 0.43, 0.59, opacity * 0.38), true, -1.0, true)
	canvas.draw_arc(center, 116.0, 1.8, 4.7, 32, Color(0.94, 0.96, 1.0, opacity * 0.74), 4.0, true)


static func satellite(canvas: CanvasItem, point: Vector2, opacity: float) -> void:
	var metal := Color(0.78, 0.88, 0.96, opacity * 0.85)
	canvas.draw_line(point - Vector2(36, 0), point + Vector2(36, 0), metal, 4.0, true)
	canvas.draw_rect(Rect2(point - Vector2(11, 13), Vector2(22, 26)), metal)
	for side in [-1.0, 1.0]:
		var size := Vector2(30, 17)
		var panel := Rect2(point + Vector2(side * 37.0, 0) - size * 0.5, size)
		canvas.draw_rect(panel, Color(0.36, 0.53, 0.79, opacity))
		canvas.draw_rect(panel, metal, false, 1.8)
	canvas.draw_arc(point - Vector2(0, 18), 11.0, 0.14, 3.02, 18, metal, 3.0, true)


static func planet(canvas: CanvasItem, center: Vector2, index: int, opacity: float) -> void:
	var radius: float = PLANET_RADIUS[index]
	var shade: Color = PLANET_TINT[index]
	shade.a = opacity * 0.9
	if index == 2:
		_rings(canvas, center, radius, opacity, false)
	canvas.draw_circle(center, radius, shade, true, -1.0, true)
	for i in range(-3, 4):
		var latitude := float(i) * radius * 0.22
		var chord := sqrt(radius * radius - latitude * latitude) * 0.95
		var band := shade.lightened(0.30) if i % 2 == 0 else shade.darkened(0.27)
		band.a = opacity * (0.53 if index in [1, 2] else 0.26)
		canvas.draw_line(center + Vector2(-chord, latitude), center + Vector2(chord, latitude), band, radius * 0.105, true)
	canvas.draw_arc(center, radius - 3.0, 2.8, 5.45, 40, Color(1.0, 0.94, 0.88, opacity * 0.46), 5.0, true)
	if index == 1:
		canvas.draw_circle(center + Vector2(58, 48), 19.0, Color(0.67, 0.32, 0.27, opacity * 0.63), true, -1.0, true)
	if index == 2:
		_rings(canvas, center, radius, opacity, true)


static func _rings(canvas: CanvasItem, center: Vector2, radius: float, opacity: float, front: bool) -> void:
	for band in 3:
		var points := PackedVector2Array()
		var major := radius * (1.52 + band * 0.14)
		var minor := radius * (0.37 + band * 0.047)
		for i in 37:
			var angle := float(i) * PI / 36.0 + (0.0 if front else PI)
			points.append(center + Vector2(cos(angle) * major, sin(angle) * minor).rotated(-0.28))
		canvas.draw_polyline(points, Color(0.91, 0.80, 0.65, opacity * (0.85 - band * 0.14)), 7.0 - band, true)
