extends RefCounted
## Estimates the vertical load and overturning moment carried by each floor joint.

enum Level { EASY, MEDIUM, HARD }

const NAMES := ["Easy", "Medium", "Hard"]
const SUPPORT_MARGIN := [1.0, 0.95, 0.90]
const INCLINATION_PENALTY := [0.25, 0.45, 0.65]
const WARNING_LOAD := 0.65
const CRITICAL_LOAD := 0.85
const FAILURE_LOAD := 1.0


class JointLoad:
	var utilization := 0.0
	var support_floor := 0
	var direction := 0.0
	var pivot := Vector2.ZERO


static func assess(poses: Array[Transform2D], floor_size: Vector2, level: Level) -> JointLoad:
	var weakest := JointLoad.new()
	var half_size := floor_size * 0.5
	var full_load_x := 0.0
	var margin: float = SUPPORT_MARGIN[level]
	var tilt_factor: float = INCLINATION_PENALTY[level]
	# Floors share the same settled mass. Suffix sums give the true center of gravity
	# of all floors above each joint, even after lower nodes are freed from the scene.
	for i in range(poses.size() - 2, -1, -1):
		var lower := poses[i]
		var upper := poses[i + 1]
		var height_above := poses.size() - i - 1
		full_load_x += upper.origin.x

		# Project the two facing edges onto the horizontal axis. Only their overlap
		# can carry compression. A load outside that overlap has no restoring moment.
		var roof := lower.origin - lower.y * half_size.y
		var sill := upper.origin + upper.y * half_size.y
		var roof_radius := absf(lower.x.x) * half_size.x
		var sill_radius := absf(upper.x.x) * half_size.x
		var left := maxf(roof.x - roof_radius, sill.x - sill_radius)
		var right := minf(roof.x + roof_radius, sill.x + sill_radius)
		var span := maxf(right - left, 0.0)
		var contact_center := (left + right) * 0.5
		var contact_radius := maxf(span * 0.5, 0.01)
		var effective_radius := maxf(contact_radius * margin, 0.01)

		var cog_x := full_load_x / height_above
		var lever := cog_x - contact_center
		var inclination := (absf(lower.x.y) + absf(upper.x.y)) * 0.5
		var utilization := absf(lever) / effective_radius + inclination * tilt_factor

		# Level faces with zero overlap cannot carry a load at any eccentricity.
		if span <= 0.0:
			utilization = maxf(utilization, FAILURE_LOAD)
		if utilization > weakest.utilization:
			weakest.utilization = utilization
			weakest.support_floor = i
			# For a centered but tilted/overloaded joint, tip toward the overhang or slope.
			if is_zero_approx(lever):
				lever = upper.origin.x - lower.origin.x
			if is_zero_approx(lever):
				lever = lower.x.y + upper.x.y
			weakest.direction = -1.0 if lever < 0.0 else 1.0
			var edge_x := left if weakest.direction < 0.0 else right
			var distance_on_roof := (edge_x - roof.x) / maxf(0.01, lower.x.x)
			weakest.pivot = Vector2(edge_x, roof.y + distance_on_roof * lower.x.y)
	return weakest
