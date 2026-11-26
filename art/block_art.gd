extends RefCounted
## Replace this painter with a nine-slice block texture to change the tower art.

static var _blocks: Dictionary[int, StyleBoxFlat] = {}
static var _shadow := _make_box(Color(0.07, 0.08, 0.14, 0.24), 12)

static func paint(canvas: CanvasItem, rect: Rect2, shade: Color) -> void:
	if rect.size.x < 2.0:
		rect.position.x -= (2.0 - rect.size.x) * 0.5
		rect.size.x = 2.0
	var radius := clampi(int(rect.size.x * 0.5), 0, 12)
	if radius >= 4 and shade.a >= 0.999:
		canvas.draw_style_box(_shadow, Rect2(rect.position + Vector2(0.0, 5.0), rect.size))
	var base := _block_style(shade, radius)
	canvas.draw_style_box(base, rect)
	# A short color ramp preserves the rounded outer edge on narrow fragments.
	var inset := minf(float(radius) * 0.65, rect.size.x * 0.22)
	var panel := Rect2(rect.position + Vector2(inset, 5.0), rect.size - Vector2(inset * 2.0, 10.0))
	if panel.size.y <= 0.0:
		return
	var top := shade.lightened(0.10)
	var bottom := shade.darkened(0.075)
	canvas.draw_polygon(
		PackedVector2Array([panel.position, Vector2(panel.end.x, panel.position.y), panel.end, Vector2(panel.position.x, panel.end.y)]),
		PackedColorArray([top, top, bottom, bottom])
	)


static func _block_style(shade: Color, radius: int) -> StyleBoxFlat:
	var key := shade.to_rgba32() * 16 + radius
	var opaque := shade.a >= 0.999
	if opaque and _blocks.has(key):
		return _blocks[key]
	var base := _make_box(shade, radius)
	base.border_width_top = 3
	base.border_color = shade.lightened(0.34)
	if opaque:
		if _blocks.size() >= 160:
			_blocks.clear()
		_blocks[key] = base
	return base


static func _make_box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box
