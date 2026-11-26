extends Node2D
## Procedural scenery. The gradient shader blends the skies behind these silhouettes.

const Zones = preload("res://scripts/zones.gd")
const Bodies = preload("res://art/celestial.gd")
const SIZE := Vector2(1080.0, 1920.0)
const TOP := [Color("#377cb3"), Color("#183d6d"), Color("#101d44"), Color("#080d24"), Color("#150e23"), Color("#130e24"), Color("#130f27"), Color("#091d29"), Color("#101432"), Color("#100d27")]
const MID := [Color("#5eacc8"), Color("#598fc2"), Color("#214479"), Color("#18254a"), Color("#3b2236"), Color("#34213a"), Color("#33264a"), Color("#174052"), Color("#233867"), Color("#241b48")]
const BOTTOM := [Color("#c3d7c1"), Color("#bad8e2"), Color("#83c4df"), Color("#293f62"), Color("#472a44"), Color("#57394a"), Color("#4a3760"), Color("#215d65"), Color("#293f71"), Color("#392751")]

var zone := 0
var _previous := 0
var _score := 0
var _blend := 1.0
var _time := 0.0
var _since_draw := 0.0
var _scroll := 0.0
var _scroll_target := 0.0
var _stars: Array[Vector3] = []
var _far_buildings: Array[Rect2] = []
var _near_buildings: Array[Rect2] = []

@onready var _shader: ShaderMaterial = $"../Gradient".material


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4719
	for i in 126:
		_stars.append(Vector3(rng.randf_range(0.0, SIZE.x), rng.randf_range(0.0, SIZE.y), rng.randf()))
	_buildings(rng, _far_buildings, 1815.0, 197.0)
	_buildings(rng, _near_buildings, 1960.0, 235.0)
	get_viewport().size_changed.connect(queue_redraw)
	_redraw()


func set_height(score: int, classic: bool, immediate := false) -> void:
	_score = score
	_scroll_target = score * 55.0
	var target := 0 if classic else Zones.at_score(score)
	if immediate:
		zone = target
		_previous = target
		_blend = 1.0
		_scroll = _scroll_target
		_redraw()
	elif target != zone:
		_previous = zone
		zone = target
		_blend = 0.0


func _process(delta: float) -> void:
	_time += delta
	_since_draw += delta
	_blend = minf(1.0, _blend + delta / 1.3)
	_scroll = lerpf(_scroll, _scroll_target, 1.0 - exp(-4.0 * delta))
	if _since_draw >= 1.0 / 30.0:
		_since_draw = fmod(_since_draw, 1.0 / 30.0)
		_redraw()


func _redraw() -> void:
	var mix_weight := smoothstep(0.0, 1.0, _blend)
	_shader.set_shader_parameter("tint_top", TOP[_previous].lerp(TOP[zone], mix_weight))
	_shader.set_shader_parameter("tint_middle", MID[_previous].lerp(MID[zone], mix_weight))
	_shader.set_shader_parameter("tint_bottom", BOTTOM[_previous].lerp(BOTTOM[zone], mix_weight))
	_shader.set_shader_parameter("nebula_strength", _level(_previous, Zones.NEBULA, 1.0, zone, mix_weight))
	_shader.set_shader_parameter("cloud_strength", 1.0 - _level(_previous, 1, 1.0, zone, mix_weight))
	_shader.set_shader_parameter("cloud_drift", sin(_time * 0.095) * 0.066)
	if zone >= Zones.NEBULA:
		var cycle := float(_score - Zones.STARTS[Zones.NEBULA]) / Zones.NEBULA_PERIOD
		var loop := floorf(cycle)
		var a := fposmod(sin(loop * 37.13 + 1.7) * 1538.16, 1.0)
		var b := fposmod(sin((loop + 1.0) * 37.13 + 1.7) * 1538.16, 1.0)
		var tint := Color.from_hsv(a, 0.65, 1.0).lerp(Color.from_hsv(b, 0.65, 1.0), smoothstep(0.0, 1.0, cycle - loop))
		_shader.set_shader_parameter("nebula_tint", tint)
		_shader.set_shader_parameter("drift", _time * 0.09)
	queue_redraw()


func _level(from: int, threshold: int, amount: float, to: int, weight: float) -> float:
	return lerpf(amount if from >= threshold else 0.0, amount if to >= threshold else 0.0, weight)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, get_viewport_rect().size / SIZE)
	var weight := smoothstep(0.0, 1.0, _blend)
	var light := _level(_previous, 2, 1.0, zone, weight) * 0.35 + _level(_previous, 3, 1.0, zone, weight) * 0.65
	if light > 0.0:
		_draw_stars(light)
	if weight < 1.0:
		_draw_zone(_previous, 1.0 - weight)
	if weight > 0.0:
		_draw_zone(zone, weight)


func _draw_zone(index: int, opacity: float) -> void:
	var progress := Zones.progress(index, _score)
	match index:
		0: _city(opacity, progress)
		1: _sky(opacity)
		2: Bodies.earth(self, Vector2(575, 2390.0 + progress * 275.0), opacity)
		3:
			Bodies.moon(self, Vector2(970.0 - progress * 790.0, 660.0 + progress * 480.0), opacity)
			Bodies.satellite(self, Vector2(fposmod(_time * 36.0 + 120.0, 1250.0) - 85.0, 930.0 + sin(_time * 0.3) * 100.0), opacity)
			Bodies.satellite(self, Vector2(1150.0 - fposmod(_time * 21.0, 1250.0), 400.0), opacity * 0.55)
		4, 5, 6, 7, 8:
			var x := lerpf(1080.0, 130.0, smoothstep(0.0, 1.0, progress))
			Bodies.planet(self, Vector2(x + sin(_time * 0.28) * 38.0, 720.0 + progress * 560.0), index - 4, opacity)


func _buildings(rng: RandomNumberGenerator, buildings: Array[Rect2], baseline: float, maximum: float) -> void:
	var x := -30.0
	while x < SIZE.x:
		var width := rng.randf_range(34.0, 92.0)
		var height := rng.randf_range(44.0, maximum)
		buildings.append(Rect2(x, baseline - height, width, height + 420.0))
		x += width + rng.randf_range(3.0, 12.0)


func _city(opacity: float, progress: float) -> void:
	var horizon_fade := opacity * (1.0 - progress * 0.30)
	_skyline(_far_buildings, Color(0.47, 0.64, 0.68, horizon_fade * 0.53), progress * 150.0, false)
	_skyline(_near_buildings, Color(0.34, 0.52, 0.57, horizon_fade * 0.70), progress * 166.0, true)
	for i in 5:
		var x := fposmod(_time * 31.0 + i * 62.0, 1200.0) - 60.0
		var y := 886.0 + sin(i * 1.45 + _time * 0.55) * 47.0 + progress * 180.0
		var wing := 8.0 + sin(_time * 8.0 + i * 1.6) * 5.0
		draw_polyline(PackedVector2Array([Vector2(x - 14.0, y - wing), Vector2(x, y), Vector2(x + 14.0, y - wing)]), Color(0.17, 0.35, 0.42, opacity * 0.64), 3.0, true)


func _skyline(buildings: Array[Rect2], color: Color, offset: float, windows: bool) -> void:
	for i in buildings.size():
		var rect := buildings[i]
		rect.position.y += offset
		draw_rect(rect, color)
		if i % 4 == 0:
			draw_rect(Rect2(rect.get_center().x - 2.0, rect.position.y - 25.0, 4.0, 27.0), color)
		if not windows:
			continue
		for row in 4:
			for column in 2:
				if (row * 7 + column + i) % 4 == 0:
					draw_rect(Rect2(rect.position + Vector2(10.0 + column * 18.0, 24.0 + row * 21.0), Vector2(6, 9)), Color(1.0, 0.73, 0.48, color.a * 0.31))


func _sky(opacity: float) -> void:
	for i in 9:
		var x := fposmod(i * 309.0 + _time * (15.0 + i * 1.5), 1430.0) - 175.0
		var y := fposmod(260.0 + i * 191.0 + _scroll * (0.08 + 0.012 * i), 1900.0)
		var size := 32.0 + (i % 4) * 12.0
		var shade := Color(0.9, 0.96, 1.0, opacity * (0.10 + 0.04 * (i % 4)))
		for j in 4:
			draw_circle(Vector2(x + j * size * 0.82, y + sin(j * 1.2) * size * 0.26), size * (0.64 + 0.12 * j), shade, true, -1.0, true)
	for i in 2:
		var plane := Vector2(fposmod(_time * (67.0 - i * 9.0) + i * 730.0, 1320.0) - 100.0, 480.0 + i * 850.0)
		var plane_color := Color(0.87, 0.94, 1.0, opacity * (0.68 - i * 0.21))
		draw_line(plane - Vector2(150, 0), plane - Vector2(28, 0), Color(0.89, 0.96, 1.0, opacity * 0.19), 2.0, true)
		draw_colored_polygon(PackedVector2Array([plane + Vector2(-30, -4), plane + Vector2(26, -4), plane + Vector2(35, 1), plane + Vector2(3, 6), plane + Vector2(-13, 19), plane + Vector2(-18, 19), plane + Vector2(-12, 5), plane + Vector2(-27, 5)]), plane_color)
	var balloon := Vector2(785.0 + sin(_time * 0.22) * 165.0, 1030.0 + sin(_time * 0.31) * 140.0)
	draw_circle(balloon, 48.0, Color(0.92, 0.48, 0.44, opacity * 0.90), true, -1.0, true)
	draw_circle(balloon - Vector2(12, 4), 30.0, Color(1.0, 0.72, 0.52, opacity * 0.75), true, -1.0, true)
	draw_line(balloon + Vector2(-21, 34), balloon + Vector2(-9, 65), Color(0.55, 0.32, 0.36, opacity), 4.0, true)
	draw_line(balloon + Vector2(21, 34), balloon + Vector2(9, 65), Color(0.55, 0.32, 0.36, opacity), 4.0, true)
	draw_rect(Rect2(balloon + Vector2(-11, 59), Vector2(22, 17)), Color(0.66, 0.41, 0.28, opacity))


func _draw_stars(opacity: float) -> void:
	for i in _stars.size():
		var star := _stars[i]
		var parallax := 0.024 if i % 3 == 0 else (0.048 if i % 3 == 1 else 0.086)
		var position_on_sky := Vector2(star.x, fposmod(star.y + _scroll * parallax, SIZE.y))
		var glint := 0.76 + 0.24 * sin(_time * 0.92 + star.x)
		var shade := Color(0.82, 0.9, 1.0, opacity * (0.25 + 0.61 * star.z) * glint)
		draw_circle(position_on_sky, 1.2 + star.z * 2.3, shade, true, -1.0, true)
		if i % 29 == 0:
			draw_line(position_on_sky - Vector2(0, 7), position_on_sky + Vector2(0, 7), shade, 1.4, true)
			draw_line(position_on_sky - Vector2(7, 0), position_on_sky + Vector2(7, 0), shade, 1.4, true)
