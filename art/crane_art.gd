extends RefCounted
## Skyport gantry and cargo rig. All tension points track the current load.

const BRIDLE_HEIGHT := 74.0
const DARK := Color("#203644")
const STEEL := Color("#537580")
const LIGHT := Color("#9db8b8")
const BRASS := Color("#e8a956")
const GLEAM := Color("#ffdb88")


static func paint(canvas: CanvasItem, upper: Vector2, eye: Vector2, floor_width := 0.0) -> void:
	var rail_y := upper.y

	canvas.draw_rect(Rect2(-40, rail_y - 9, 1160, 27), Color(0.08, 0.18, 0.23, 0.27))
	canvas.draw_rect(Rect2(-40, rail_y - 14, 1160, 23), DARK)
	canvas.draw_line(Vector2(-40, rail_y - 12), Vector2(1120, rail_y - 12), LIGHT, 3.0, true)
	canvas.draw_line(Vector2(-40, rail_y + 6), Vector2(1120, rail_y + 6), STEEL, 4.0, true)
	for i in 10:
		canvas.draw_circle(Vector2(16 + 116 * i, rail_y - 3), 3.0, LIGHT, true, -1.0, true)

	canvas.draw_line(upper, eye, DARK, 6.0, true)
	canvas.draw_line(upper - Vector2(1.6, 0), eye - Vector2(1.6, 0), LIGHT, 1.5, true)
	canvas.draw_rect(Rect2(upper - Vector2(39, 14), Vector2(78, 43)), DARK)
	canvas.draw_rect(Rect2(upper - Vector2(35, 11), Vector2(70, 30)), BRASS)
	canvas.draw_rect(Rect2(upper - Vector2(35, 11), Vector2(70, 4)), GLEAM)
	for side in [-1.0, 1.0]:
		var hub := upper + Vector2(side * 24.0, 4.0)
		canvas.draw_circle(hub, 8.0, DARK, true, -1.0, true)
		canvas.draw_circle(hub, 3.0, LIGHT, true, -1.0, true)

	if floor_width > 0.0:
		var inset := minf(17.0, floor_width * 0.16)
		var left := eye + Vector2(-floor_width * 0.5 + inset, BRIDLE_HEIGHT + 4.0)
		var right := eye + Vector2(floor_width * 0.5 - inset, BRIDLE_HEIGHT + 4.0)
		_bridle(canvas, eye + Vector2(0, 12), left)
		_bridle(canvas, eye + Vector2(0, 12), right)

	canvas.draw_circle(eye, 18.0, DARK, true, -1.0, true)
	canvas.draw_circle(eye - Vector2(1.0, 1.0), 14.0, BRASS, true, -1.0, true)
	canvas.draw_arc(eye, 14.0, 2.95, 5.65, 15, GLEAM, 2.5, true)
	canvas.draw_circle(eye, 5.0, DARK, true, -1.0, true)


static func _bridle(canvas: CanvasItem, eye: Vector2, anchor: Vector2) -> void:
	canvas.draw_line(eye, anchor, DARK, 5.0, true)
	canvas.draw_line(eye - Vector2(0, 1.1), anchor - Vector2(0, 1.1), LIGHT, 1.0, true)
	canvas.draw_circle(anchor, 6.0, GLEAM, true, -1.0, true)


static func dock(canvas: CanvasItem, y: float, width: float) -> void:
	canvas.draw_rect(Rect2(0, y, width, 410), Color("#263d4d"))
	canvas.draw_rect(Rect2(0, y + 12, width, 34), DARK)
	canvas.draw_line(Vector2(0, y + 46), Vector2(width, y + 46), STEEL, 3.0, true)
	for i in range(0, int(width), 84):
		var x := float(i)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y + 10), Vector2(x + 43, y + 10), Vector2(x + 51, y), Vector2(x + 8, y)]), BRASS)
	for i in range(36, int(width), 112):
		canvas.draw_circle(Vector2(i, y + 28), 3.0, LIGHT, true, -1.0, true)
