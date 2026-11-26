extends RigidBody2D
## Each floor keeps the same square footprint for its art, mass, and collision.

const Art = preload("res://art/floor_art.gd")
const SIZE := Vector2(460.0, 460.0)

static var _shape := _make_shape()

var floor_index := 0
var checkpoint := Transform2D.IDENTITY
var _art_pose := Transform2D.IDENTITY
var _ground_shift := Vector2.ZERO


func _init() -> void:
	gravity_scale = 3.2
	linear_damp = 0.25
	angular_damp = 0.65
	continuous_cd = CCD_MODE_CAST_SHAPE
	contact_monitor = true
	max_contacts_reported = 8

	var collision := CollisionShape2D.new()
	collision.shape = _shape
	add_child(collision)


func become_support() -> void:
	# Settled floors keep equal mass so center-of-gravity and tipping torques stay accurate.
	mass = 1.0
	linear_damp = 0.45
	angular_damp = 0.95


func roof_y() -> float:
	# Project both half-extents onto the vertical axis to include a tilted corner.
	var vertical_extent := absf(transform.x.y) * SIZE.x * 0.5 + absf(transform.y.y) * SIZE.y * 0.5
	return position.y - vertical_extent


func bounds() -> Rect2:
	# Project the rotated collision rectangle onto the camera's axes.
	var extent := (transform.x.abs() * SIZE.x + transform.y.abs() * SIZE.y) * 0.5
	return Rect2(position - extent, extent * 2.0)


func checkpoint_here() -> void:
	checkpoint = transform


func stage_ground_drop(shift: Vector2) -> void:
	_ground_shift = shift
	sleeping = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _ground_shift == Vector2.ZERO:
		return
	# Move the actual physics body so integration cannot restore its old position.
	var pose := state.transform
	pose.origin += _ground_shift
	state.transform = pose
	var velocity := state.linear_velocity
	velocity.y = clampf(velocity.y, 450.0, 1500.0)
	state.linear_velocity = velocity
	_ground_shift = Vector2.ZERO


func show_load_deflection(angle: float, pivot := Vector2.ZERO) -> void:
	var local_pose := Transform2D.IDENTITY
	if not is_zero_approx(angle):
		# Use the offset in drawing space to keep precision high above the dock.
		var local_pivot := (pivot - position).rotated(-rotation)
		local_pose = Transform2D(angle, local_pivot - local_pivot.rotated(angle))
	if not local_pose.is_equal_approx(_art_pose):
		_art_pose = local_pose
		queue_redraw()


func _draw() -> void:
	draw_set_transform_matrix(_art_pose)
	Art.paint(self, Rect2(-SIZE * 0.5, SIZE), floor_index)


static func _make_shape() -> RectangleShape2D:
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	return shape
