extends Node2D
## Releases full rigid bodies and scores each floor after it comes to rest on the stack.

signal placed(perfect: bool)
signal impacted
signal missed
signal structure_overloaded(load: Stability.JointLoad)
signal ground_shot_started

enum FallShot { TOP, GROUND, IMPACT, DONE }

const Floor = preload("res://scripts/floor_body.gd")
const FloorArt = preload("res://art/floor_art.gd")
const Crane = preload("res://art/crane_art.gd")
const Effects = preload("res://scripts/stack_effects.gd")
const Stability = preload("res://scripts/tower_stability.gd")
const CENTER := 540.0
const BASE_WIDTH := Floor.SIZE.x
const BLOCK_HEIGHT := Floor.SIZE.y
const DOCK_WIDTH := 1280.0
const GROUND_Y := BLOCK_HEIGHT + 120.0
const LEFT_EDGE := 46.0
const RIGHT_EDGE := 1034.0
const PERFECT_TOLERANCE := 4.0
const SWING_AMPLITUDE := deg_to_rad(35.0)
const ROPE_LENGTH := (RIGHT_EDGE - LEFT_EDGE - BASE_WIDTH) * 0.5 / sin(SWING_AMPLITUDE)
const MAX_SWING_SPEED := 1.67
const SETTLE_TIME := 0.22
const DROP_TIMEOUT := 4.6
const LIVE_FLOORS := 2
const MAX_HISTORY := 36
const DEFLECTED_FLOORS := 8
const MAX_LOAD_LEAN := deg_to_rad(3.4)
const LEAN_SPRING := 76.0
const LEAN_DAMPING := 10.0
const TOP_SHOT_TIME := 0.55
const IMPACT_HOLD_TIME := 0.74
const GROUND_ENTRY_CLEARANCE := 800.0
const COLLAPSE_FRAME_FLOORS := 9
const COLLAPSE_PADDING := Vector2(280.0, 620.0)

var score := 0
var combo := 0
var active := false
var landed: Array[Floor] = []
var moving := Rect2()
var direction := 1.0
var speed := 0.0
var camera_height := 0.0
var rail_safe_top := 0.0
var structural_load := Stability.JointLoad.new()
var failure_support_floor := -1

var _daily := false
var _difficulty := Stability.Level.EASY
var _load_history: Array[Transform2D] = []
var _fall_shot := FallShot.DONE
var _shot_age := 0.0
var _collapse_frame_start := 0
var _debris: Array[Floor] = []
var _impact_body: Floor
var _impact_y := 0.0
var _ground_cut_pending := false
var _rng := RandomNumberGenerator.new()
var _effects := Effects.new()
var _material := PhysicsMaterial.new()
var _dock: StaticBody2D
var _ground: StaticBody2D
var _falling: Floor
var _release_rope := Vector2.ZERO
var _drop_age := 0.0
var _settled_for := 0.0
var _had_contact := false
var _hit_support := false
var _approach_speed := 0.0
var _load_lean := 0.0
var _load_lean_velocity := 0.0
var _perfect_approach := false
var _failed := false
var _shake_age := 0.0
var _swing_phase := 0.0
var _spawn_phase := 0.0

@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material.friction = 0.96
	_material.bounce = 0.0
	_create_dock()
	_create_ground()
	_effects.z_index = 1
	add_child(_effects)
	reset_run(false, 0)


func reset_run(daily: bool, seed_value: int, difficulty := Stability.Level.EASY) -> void:
	_clear_collapse_view()
	_discard_falling()
	for floor in landed:
		_discard(floor)
	landed.clear()
	_daily = daily
	_difficulty = difficulty
	_load_history.clear()
	structural_load = Stability.JointLoad.new()
	failure_support_floor = -1
	_load_lean = 0.0
	_load_lean_velocity = 0.0
	_rng.seed = seed_value
	score = 0
	combo = 0
	_failed = false
	_shake_age = 0.0
	_effects.clear()
	var base := _create_floor(Transform2D(0.0, Vector2(CENTER, BLOCK_HEIGHT * 0.5)), 0, true)
	base.checkpoint_here()
	landed.append(base)
	if _difficulty != Stability.Level.EASY:
		_load_history.append(base.checkpoint)
	_reset_camera()
	_spawn_next()


func resume_after_miss() -> void:
	_clear_collapse_view()
	_discard_falling()
	# Leaving the collapse bodies in the solver can carry impact contacts back to
	# the checkpoint. Create fresh supports so the saved tower starts at rest.
	for i in landed.size():
		var debris := landed[i]
		var anchored := debris.floor_index == 0 or i < landed.size() - LIVE_FLOORS
		var restored := _create_floor(debris.checkpoint, debris.floor_index, anchored)
		if restored.floor_index > 0:
			restored.become_support()
		restored.checkpoint_here()
		restored.sleeping = true
		landed[i] = restored
		_discard(debris)
	_failed = false
	failure_support_floor = -1
	_load_lean = 0.0
	_load_lean_velocity = 0.0
	_shake_age = 0.0
	_reset_camera()
	_effects.clear()
	# Retry the same approach without consuming another value from the Daily generator.
	_prepare_approach()


func can_accept_tap() -> bool:
	return active and not _failed and _falling == null


func drop() -> void:
	if not can_accept_tap():
		return
	var pivot := _crane_pivot()
	var release := _hover_rect(pivot)
	_release_rope = _hook_position(release) - pivot
	var top: Floor = landed.back()
	_perfect_approach = absf(release.get_center().x - top.position.x) <= PERFECT_TOLERANCE
	_drop_age = 0.0
	_settled_for = 0.0
	_had_contact = false
	_hit_support = false
	_approach_speed = 0.0
	active = false
	_falling = _create_floor(Transform2D(0.0, release.get_center()), score + 1)


func _physics_process(delta: float) -> void:
	if landed.is_empty():
		return
	if _failed:
		_step_collapse_view(delta)
		return
	var first_falling := _first_falling_floor()
	if first_falling >= 0:
		_begin_collapse_view(first_falling)
		return
	if _falling != null:
		_evaluate_drop(delta)
	elif active:
		_update_approach(delta)


func _evaluate_drop(delta: float) -> void:
	_drop_age += delta
	var support: Floor = landed.back()
	var offset := _falling.position - support.position
	var contacts := _falling.get_colliding_bodies()
	var touching_support := support in contacts
	if _difficulty != Stability.Level.EASY and not _hit_support:
		if touching_support:
			_hit_support = true
			var impact := clampf(_approach_speed / 1100.0, 0.0, 1.0)
			# A hit makes an already-loaded joint flex in the direction of its load.
			_load_lean_velocity += _signed_load() * impact * 0.36
		else:
			_approach_speed = maxf(_approach_speed, _falling.linear_velocity.y)
	if not contacts.is_empty() and not _had_contact:
		_had_contact = true
		_shake_age = 0.18
		impacted.emit()

	# Contact, geometry and low motion must agree before a placement counts.
	var supported := touching_support and offset.y < -BLOCK_HEIGHT * 0.72 and absf(offset.x) < BASE_WIDTH * 0.55
	if supported and _is_calm(_falling) and _upper_tower_is_calm():
		_settled_for += delta
		if _settled_for >= SETTLE_TIME:
			_land()
			return
	else:
		_settled_for = 0.0

	if _dock in contacts or _ground in contacts or offset.y > BLOCK_HEIGHT * 0.70 or _drop_age >= DROP_TIMEOUT:
		_begin_collapse_view(landed.size())


func _is_calm(floor: Floor) -> bool:
	return floor.linear_velocity.length_squared() < 28.0 * 28.0 and absf(floor.angular_velocity) < 0.21 and absf(floor.rotation) < 0.30


func _upper_tower_is_calm() -> bool:
	for i in range(maxi(1, landed.size() - LIVE_FLOORS), landed.size()):
		if not _is_calm(landed[i]):
			return false
	return true


func _first_falling_floor() -> int:
	for i in range(maxi(1, landed.size() - LIVE_FLOORS), landed.size()):
		var floor := landed[i]
		if floor.position.y > floor.checkpoint.origin.y + BLOCK_HEIGHT * 0.74 or absf(floor.rotation) > 0.93:
			return i
	return -1


func _land() -> void:
	if not _accept_structural_load():
		return
	var perfect := _perfect_approach
	score += 1
	combo = combo + 1 if perfect else 0
	_falling.become_support()
	landed.append(_falling)
	_falling = null
	if landed.size() > DEFLECTED_FLOORS:
		landed[landed.size() - DEFLECTED_FLOORS - 1].show_load_deflection(0.0)

	# Keeping the original pose makes Continue independent of subsequent tumbling.
	for i in range(maxi(1, landed.size() - LIVE_FLOORS - 1), landed.size()):
		var floor := landed[i]
		floor.checkpoint_here()
		floor.sleeping = true
		if i < landed.size() - LIVE_FLOORS:
			floor.freeze = true
	if landed.size() > MAX_HISTORY:
		_discard(landed.pop_front())

	if perfect:
		var top: Floor = landed.back()
		_effects.burst(top.position - Vector2(0.0, BLOCK_HEIGHT * 0.5), Color("#ffe1a0"))
	_spawn_next()
	placed.emit(perfect)


func _accept_structural_load() -> bool:
	var poses: Array[Transform2D] = []
	var first_floor := 0
	if _difficulty == Stability.Level.EASY:
		# The anchor and up to two moving supports carry the new floor in Easy.
		var first := maxi(0, landed.size() - Stability.EASY_LOAD_FLOORS)
		first_floor = landed[first].floor_index
		for i in range(first, landed.size()):
			poses.append(landed[i].transform)
	else:
		poses = _load_history.duplicate()
		# Include the settled poses of the bodies that moved during this impact.
		for i in range(maxi(1, landed.size() - LIVE_FLOORS), landed.size()):
			var floor := landed[i]
			poses[floor.floor_index] = floor.transform
	poses.append(_falling.transform)
	var load := Stability.assess(poses, Floor.SIZE, _difficulty)
	load.support_floor += first_floor
	if load.utilization >= Stability.FAILURE_LOAD:
		_start_structural_collapse(load)
		return false
	if _difficulty != Stability.Level.EASY:
		_load_history = poses
		structural_load = load
	return true


func _start_structural_collapse(load: Stability.JointLoad) -> void:
	failure_support_floor = load.support_floor
	# Release the retained bodies above the slipped joint. Off-screen levels
	# outside the retained window contribute load without requiring extra bodies.
	var lowest_simulated_floor := maxi(load.support_floor + 1, landed.front().floor_index)
	var first_unstable: int = lowest_simulated_floor - landed.front().floor_index
	_begin_collapse_view(first_unstable)
	var pivot := load.pivot
	var lowest := landed[first_unstable] if first_unstable < landed.size() else _falling
	pivot.y = minf(pivot.y, lowest.bounds().end.y)
	for floor in _debris:
		_release_support(floor, pivot, load.direction)
	structure_overloaded.emit(load)


func _release_support(floor: Floor, pivot: Vector2, tilt: float) -> void:
	floor.freeze = false
	floor.sleeping = false
	# Start the tumble around the edge that lost support, then let gravity and
	# collisions carry the floors down. The upper floors move farther per turn.
	var arm := floor.position - pivot
	floor.angular_velocity = tilt * 0.66
	floor.linear_velocity = (Vector2(-arm.y, arm.x) * floor.angular_velocity).limit_length(780.0)


func _begin_collapse_view(first_unstable: int) -> void:
	_failed = true
	active = false
	combo = 0
	_fall_shot = FallShot.TOP
	_shot_age = 0.0
	_shake_age = 0.29
	# Keep one support floor when it is nearby. Limit the framed span so tall
	# runs still show large, legible floors as the upper section falls away.
	_collapse_frame_start = maxi(first_unstable - 2, maxi(landed.size() - COLLAPSE_FRAME_FLOORS, 0))
	for i in range(first_unstable, landed.size()):
		_debris.append(landed[i])
	if _falling != null:
		_debris.append(_falling)


func _step_collapse_view(delta: float) -> void:
	if _fall_shot == FallShot.DONE:
		return
	_shot_age += delta
	if _fall_shot == FallShot.IMPACT:
		if _shot_age >= IMPACT_HOLD_TIME:
			_fall_shot = FallShot.DONE
			missed.emit()
		return
	_detect_ground_contact()
	if _fall_shot == FallShot.TOP and _shot_age >= TOP_SHOT_TIME:
		_fall_shot = FallShot.GROUND
		_shot_age = 0.0
		ground_shot_started.emit()
		if _impact_body == null and _lowest_debris().bounds().end.y < GROUND_Y - GROUND_ENTRY_CLEARANCE * 1.65:
			_cut_to_ground_approach()
	if _fall_shot == FallShot.GROUND:
		if _impact_body != null:
			_fall_shot = FallShot.IMPACT
			_shot_age = 0.0
			_shake_age = 0.36
			_effects.ground_burst(Vector2(_impact_body.position.x, _impact_y))
			impacted.emit()
		elif _shot_age >= 1.65:
			# A floor can catch on the standing section. Continue the shot beside
			# the dock so the landing is still visible after a failed placement.
			_cut_to_ground_approach()


func _detect_ground_contact() -> void:
	if _impact_body != null:
		return
	for floor in _debris:
		var contacts := floor.get_colliding_bodies()
		if _ground in contacts or _dock in contacts:
			_impact_body = floor
			_impact_y = BLOCK_HEIGHT if _dock in contacts else GROUND_Y
			return


func _lowest_debris() -> Floor:
	var lowest := _debris.front() as Floor
	for floor in _debris:
		if floor.position.y > lowest.position.y:
			lowest = floor
	return lowest


func _cut_to_ground_approach() -> void:
	# Cut past the long stretch of sky, preserving the debris' spacing and rotation.
	# The last part of the fall and impact still run against solid physics bodies.
	var lead := _lowest_debris()
	var direction_x := lead.linear_velocity.x
	if absf(direction_x) < 25.0:
		direction_x = lead.position.x - CENTER
	var side := -1.0 if direction_x < 0.0 else 1.0
	var entry_x := CENTER + side * (DOCK_WIDTH * 0.5 + BASE_WIDTH)
	var shift := Vector2(entry_x - lead.position.x, GROUND_Y - GROUND_ENTRY_CLEARANCE - lead.bounds().end.y)
	for floor in _debris:
		floor.stage_ground_drop(shift)
	_shot_age = 0.0
	_ground_cut_pending = true


func _clear_collapse_view() -> void:
	_fall_shot = FallShot.DONE
	_shot_age = 0.0
	_debris.clear()
	_impact_body = null
	_ground_cut_pending = false


func _spawn_next() -> void:
	direction = 1.0 if score % 2 == 0 else -1.0
	speed = minf(1.4 + 0.30 * (1.0 - exp(-float(score) / 95.0)), MAX_SWING_SPEED)
	var phase_offset := 0.0
	if _daily:
		speed = minf(speed * _rng.randf_range(0.93, 1.07), MAX_SWING_SPEED)
		phase_offset = _rng.randf_range(0.0, 0.30)
	_spawn_phase = -direction * PI * 0.5 + phase_offset
	_prepare_approach()


func _prepare_approach() -> void:
	_swing_phase = _spawn_phase
	direction = 1.0 if score % 2 == 0 else -1.0
	moving.size = Vector2(BASE_WIDTH, BLOCK_HEIGHT)
	_update_held_position()
	active = true
	queue_redraw()


func _update_approach(delta: float) -> void:
	_swing_phase = fposmod(_swing_phase + speed * delta, TAU)
	direction = 1.0 if cos(_swing_phase) >= 0.0 else -1.0
	_update_held_position()


func _update_held_position() -> void:
	var top: Floor = landed.back()
	moving.position = Vector2(CENTER + _swing_offset().x - BASE_WIDTH * 0.5, top.position.y - BLOCK_HEIGHT * 1.5)


func _swing_offset() -> Vector2:
	var angle := SWING_AMPLITUDE * sin(_swing_phase)
	return Vector2(sin(angle), cos(angle)) * ROPE_LENGTH


func _process(delta: float) -> void:
	if not _failed:
		camera_height = lerpf(camera_height, _camera_target(), 1.0 - exp(-7.5 * delta))
		camera.position = Vector2(CENTER, camera_height)
	elif _fall_shot == FallShot.TOP:
		_follow_collapse(delta)
	elif _fall_shot != FallShot.DONE:
		if _ground_cut_pending:
			if _lowest_debris().bounds().end.y >= GROUND_Y - GROUND_ENTRY_CLEARANCE * 1.20:
				_ground_cut_pending = false
				_frame_ground(1.0)
		else:
			_frame_ground(1.0 - exp(-9.0 * delta))
	_shake_age = maxf(0.0, _shake_age - delta)
	var strength := _shake_age * 31.0
	camera.offset = Vector2(sin(_shake_age * 174.0), cos(_shake_age * 137.0)) * strength
	if _difficulty != Stability.Level.EASY:
		_update_load_deflection(delta)
	queue_redraw()


func _follow_collapse(delta: float) -> void:
	var bounds := landed[_collapse_frame_start].bounds()
	for i in range(_collapse_frame_start + 1, landed.size()):
		bounds = bounds.merge(landed[i].bounds())
	if _falling != null:
		bounds = bounds.merge(_falling.bounds())

	var target_zoom := _fitted_zoom(bounds)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * target_zoom, 1.0 - exp(-5.0 * delta))
	# Leave more room below the falling floors and follow their live positions.
	var focus := bounds.get_center() + Vector2(0.0, 90.0)
	camera.position = camera.position.lerp(focus, 1.0 - exp(-7.5 * delta))


func _frame_ground(weight: float) -> void:
	var lead := _impact_body if _impact_body != null else _lowest_debris()
	var bounds := lead.bounds()
	for floor in _debris:
		if floor.position.distance_squared_to(lead.position) < 1150.0 * 1150.0:
			bounds = bounds.merge(floor.bounds())
	bounds = bounds.expand(Vector2(lead.position.x, GROUND_Y + 110.0))
	var target_zoom := _fitted_zoom(bounds)
	var ground_focus := GROUND_Y - get_viewport_rect().size.y * 0.20 / target_zoom
	var focus := Vector2(bounds.get_center().x, minf(bounds.get_center().y, ground_focus))
	camera.zoom = camera.zoom.lerp(Vector2.ONE * target_zoom, weight)
	camera.position = camera.position.lerp(focus, weight)


func _fitted_zoom(bounds: Rect2) -> float:
	var fit := get_viewport_rect().size / (bounds.size + COLLAPSE_PADDING)
	return minf(0.68, minf(fit.x, fit.y))


func _reset_camera() -> void:
	camera_height = _camera_target()
	camera.position = Vector2(CENTER, camera_height)
	camera.zoom = Vector2.ONE
	camera.offset = Vector2.ZERO


func _signed_load() -> float:
	return structural_load.direction * smoothstep(0.10, Stability.FAILURE_LOAD, structural_load.utilization)


func _update_load_deflection(delta: float) -> void:
	# Ease toward the flex predicted by the settled joint loads. A landing kicks
	# the spring once, then the response damps out with no ambient motion.
	var target := 0.0 if _failed else _signed_load() * MAX_LOAD_LEAN
	var step := minf(delta, 0.04)
	_load_lean_velocity += (target - _load_lean) * LEAN_SPRING * step
	_load_lean_velocity *= exp(-LEAN_DAMPING * step)
	_load_lean += _load_lean_velocity * step
	if absf(target - _load_lean) < 0.0001 and absf(_load_lean_velocity) < 0.001:
		_load_lean = target
		_load_lean_velocity = 0.0

	# Rotate the visible tower around the top contact center so the flex doesn't
	# shift the aiming point. The load model and rigid bodies still decide failure.
	var top: Floor = landed.back()
	var pivot := top.position - top.transform.y * BLOCK_HEIGHT * 0.5
	for i in range(maxi(0, landed.size() - DEFLECTED_FLOORS), landed.size()):
		landed[i].show_load_deflection(_load_lean, pivot)
	if _falling != null and _hit_support:
		_falling.show_load_deflection(_load_lean, pivot)


func _camera_target() -> float:
	var top: Floor = landed.back()
	return top.checkpoint.origin.y - BLOCK_HEIGHT * 0.5 - get_viewport_rect().size.y * 0.24


func _crane_pivot() -> Vector2:
	var view_top := camera_height - get_viewport_rect().size.y * 0.5
	var rail_y := view_top + 226.0 + rail_safe_top + camera.offset.y
	var top: Floor = landed.back()
	# Keep a drop gap at the lowest point while the camera catches a new floor.
	var lowest_rail := top.roof_y() - BLOCK_HEIGHT - ROPE_LENGTH - Crane.BRIDLE_HEIGHT - 54.0
	return Vector2(CENTER, minf(rail_y, lowest_rail))


func _hover_rect(pivot: Vector2) -> Rect2:
	var held := moving
	held.position.y = pivot.y + _swing_offset().y + Crane.BRIDLE_HEIGHT
	return held


func _hook_position(floor_rect: Rect2) -> Vector2:
	return Vector2(floor_rect.get_center().x, floor_rect.position.y - Crane.BRIDLE_HEIGHT)


func _draw() -> void:
	if landed.is_empty():
		return
	var view_size := get_viewport_rect().size / camera.zoom
	var view_bottom := camera.position.y + view_size.y * 0.52
	if view_bottom >= GROUND_Y:
		var left := camera.position.x - view_size.x * 0.52
		var width := view_size.x * 1.04
		draw_rect(Rect2(left, GROUND_Y, width, view_bottom - GROUND_Y + 30.0), Color("#344d57"))
		draw_rect(Rect2(left, GROUND_Y, width, 18.0), Color("#69888b"))
	if BLOCK_HEIGHT <= view_bottom:
		draw_set_transform(Vector2(CENTER - DOCK_WIDTH * 0.5, 0.0))
		Crane.dock(self, BLOCK_HEIGHT, DOCK_WIDTH)
		draw_set_transform(Vector2.ZERO)
	if _failed:
		return
	var pivot := _crane_pivot()
	if active:
		var held := _hover_rect(pivot)
		Crane.paint(self, pivot, _hook_position(held), held.size.x)
		FloorArt.paint(self, held, score + 1)
	elif _falling != null:
		var retracted := _release_rope.normalized() * 68.0
		var hook := pivot + _release_rope.lerp(retracted, smoothstep(0.0, 0.25, _drop_age))
		Crane.paint(self, pivot, hook)


func _create_floor(pose: Transform2D, index: int, anchored := false) -> Floor:
	var floor := Floor.new()
	floor.transform = pose
	floor.floor_index = index
	floor.freeze = anchored
	floor.physics_material_override = _material
	add_child(floor)
	return floor


func _create_dock() -> void:
	_dock = StaticBody2D.new()
	_dock.position = Vector2(CENTER, BLOCK_HEIGHT + 60.0)
	_dock.physics_material_override = _material
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(DOCK_WIDTH, 120.0)
	collision.shape = shape
	_dock.add_child(collision)
	add_child(_dock)


func _create_ground() -> void:
	_ground = StaticBody2D.new()
	_ground.position.y = GROUND_Y
	_ground.physics_material_override = _material
	var shape := WorldBoundaryShape2D.new()
	shape.normal = Vector2.UP
	var surface := CollisionShape2D.new()
	surface.shape = shape
	_ground.add_child(surface)
	add_child(_ground)


func _discard_falling() -> void:
	if _falling != null:
		_discard(_falling)
		_falling = null


func _discard(floor: Floor) -> void:
	remove_child(floor)
	floor.queue_free()
