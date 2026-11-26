extends RefCounted
## Estimates the vertical load and overturning moment carried by each floor joint.

enum Level { EASY, MEDIUM, HARD }

const NAMES := ["Easy", "Medium", "Hard"]
const EASY_LOAD_FLOORS := 3
const NEARBY_FLOORS := 18
const DISTANT_LOAD_FRACTION := 0.12
const NEARBY_LOAD_CAPACITY := 14.0
const FULL_LOAD_CAPACITY := 12.0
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
	var first_joint := maxi(0, poses.size() - EASY_LOAD_FLOORS - 1) if level == Level.EASY else 0
	var half_size := floor_size * 0.5
	var full_load_x := 0.0
	var nearby_load_x := 0.0
	# Floors share the same settled mass. Suffix sums give both centers of gravity
	# in one pass and keep the load from old seams even after their nodes are freed.
	for i in range(poses.size() - 2, first_joint - 1, -1):
		var lower := poses[i]
		var upper := poses[i + 1]
		var height_above := poses.size() - i - 1
		full_load_x += upper.origin.x
		nearby_load_x += upper.origin.x
		if height_above > NEARBY_FLOORS:
			nearby_load_x -= poses[i + 1 + NEARBY_FLOORS].origin.x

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
		# Reduced contact and inclined faces concentrate pressure, even if the
		# group above a weak joint is later centered over its own footprint.
		var contact_loss := 1.0 - clampf(span / floor_size.x, 0.0, 1.0)
		var inclination := (absf(lower.x.y) + absf(upper.x.y)) * 0.5
		var weakness := contact_loss + inclination

		var full_lever := full_load_x / height_above - contact_center
		var lever := full_lever
		var utilization := absf(lever) / contact_radius
		if level != Level.EASY:
			var nearby_count := mini(height_above, NEARBY_FLOORS)
			# Medium emphasizes nearby loads while keeping a share of the whole tower.
			var load_count := lerpf(nearby_count, height_above, DISTANT_LOAD_FRACTION)
			var load_x := lerpf(nearby_load_x, full_load_x, DISTANT_LOAD_FRACTION)
			lever = load_x / load_count - contact_center
			utilization = absf(lever) / contact_radius + weakness * load_count / NEARBY_LOAD_CAPACITY
		if level == Level.HARD:
			var full_utilization := absf(full_lever) / contact_radius + weakness * height_above / FULL_LOAD_CAPACITY
			if full_utilization > utilization:
				utilization = full_utilization
				lever = full_lever

		# Level faces with zero overlap cannot carry a load at any eccentricity.
		if span <= 0.0:
			utilization = maxf(utilization, FAILURE_LOAD)
		if utilization > weakest.utilization:
			weakest.utilization = utilization
			weakest.support_floor = i
			# For a centered but overloaded joint, tip toward the overhang or slope.
			if is_zero_approx(lever):
				lever = upper.origin.x - lower.origin.x
			if is_zero_approx(lever):
				lever = lower.x.y + upper.x.y
			weakest.direction = -1.0 if lever < 0.0 else 1.0
			var edge_x := left if weakest.direction < 0.0 else right
			var distance_on_roof := (edge_x - roof.x) / maxf(0.01, lower.x.x)
			weakest.pivot = Vector2(edge_x, roof.y + distance_on_roof * lower.x.y)
	return weakest
