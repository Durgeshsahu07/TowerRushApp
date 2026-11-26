extends RefCounted
## Held and falling floors use the same full illustration.

const ATLAS = preload("res://art/skyport_floors.png")
const FRAMES := [
	Rect2(23, 146, 484, 301),
	Rect2(527, 147, 481, 300),
	Rect2(1028, 148, 485, 300),
	Rect2(23, 573, 484, 307),
	Rect2(526, 574, 483, 306),
	Rect2(1028, 573, 485, 307),
]
const MASONRY := [Color("#426c64"), Color("#a7573e"), Color("#394c75"), Color("#bb9661"), Color("#713b43"), Color("#587069")]


static func paint(canvas: CanvasItem, rect: Rect2, floor_index: int) -> void:
	var index := posmod(floor_index, FRAMES.size())
	var frame: Rect2 = FRAMES[index]
	var tint := Color.from_hsv(fposmod(float(floor_index) * 0.009, 1.0), 0.07, 1.0)
	var facade_height := rect.size.x * frame.size.y / frame.size.x
	var band_height := (rect.size.y - facade_height) * 0.5
	var facade := Rect2(rect.position + Vector2(0.0, band_height), Vector2(rect.size.x, facade_height))
	var stone: Color = MASONRY[index] * tint
	canvas.draw_rect(rect, stone.darkened(0.20))
	_paint_band(canvas, Rect2(rect.position, Vector2(rect.size.x, band_height)), stone, false)
	_paint_band(canvas, Rect2(Vector2(rect.position.x, facade.end.y), Vector2(rect.size.x, band_height)), stone, true)
	canvas.draw_texture_rect_region(ATLAS, facade, frame, tint)


static func _paint_band(canvas: CanvasItem, band: Rect2, stone: Color, footing: bool) -> void:
	var w := band.size.x
	var h := band.size.y
	canvas.draw_rect(band.grow_individual(-w * 0.018, 0.0, -w * 0.018, 0.0), stone)
	for row in 2:
		var seam_y := band.position.y + h * (0.23 + row * 0.40)
		var grout := stone.darkened(0.27)
		canvas.draw_rect(Rect2(band.position.x, seam_y, w, h * 0.035), grout)
		for column in range(1, 5):
			var seam_x := band.position.x + w * (float(column) - float(row) * 0.35) / 5.0
			canvas.draw_rect(Rect2(seam_x, seam_y, w * 0.007, h * 0.38), grout)
	var edge_y := band.end.y - h * 0.16 if footing else band.position.y
	canvas.draw_rect(Rect2(band.position.x, edge_y, w, h * 0.16), stone.lightened(0.25))
	canvas.draw_rect(Rect2(band.position.x, edge_y, w, h * 0.042), stone.lightened(0.48))
