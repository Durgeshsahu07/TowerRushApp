extends SceneTree
## Run after import with --fixed-fps 60 and --script res://tests/smoke.gd.

const StackScene = preload("res://scenes/stack.tscn")
const Zones = preload("res://scripts/zones.gd")
const Floor = preload("res://scripts/floor_body.gd")
const Stability = preload("res://scripts/tower_stability.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _check_physics()
	await _check_early_tipping()
	_check_joint_loads()
	await _check_structural_runs()
	await _check_zones()

	var saves := root.get_node("SaveManager")
	var original_path: String = saves.storage_path
	saves.storage_path = "user://smoke_%s.cfg" % Time.get_ticks_usec()
	saves.load_profile()
	await _check_ui()
	_check_saves(saves)
	await _check_modes()
	var test_path := ProjectSettings.globalize_path(saves.storage_path)
	saves.storage_path = original_path
	saves.load_profile()
	DirAccess.remove_absolute(test_path)

	print("Stack to Space smoke checks completed with %d failures." % failures)
	quit(1 if failures else 0)


func _check_physics() -> void:
	var stack := StackScene.instantiate()
	root.add_child(stack)
	_check(stack.landed.size() == 1 and stack.direction == 1.0, "base and first approach")
	var pivot: Vector2 = stack._crane_pivot()
	var side_pose: Rect2 = stack._hover_rect(pivot)
	var side_hook: Vector2 = stack._hook_position(side_pose)
	stack._update_approach(PI * 0.5 / stack.speed)
	var center_pose: Rect2 = stack._hover_rect(pivot)
	var center_hook: Vector2 = stack._hook_position(center_pose)
	_check(is_equal_approx(pivot.distance_to(side_hook), stack.ROPE_LENGTH) and is_equal_approx(pivot.distance_to(center_hook), stack.ROPE_LENGTH), "the rope stays the same length throughout the swing")
	_check(is_equal_approx(center_hook.x, pivot.x) and center_hook.y > side_hook.y + 50.0, "the crane travels on an arc and reaches its lowest point at the center")
	var tilted: Floor = stack.landed.back()
	tilted.rotation = 0.28
	stack.camera_height += 500.0
	var above_corner: Rect2 = stack._hover_rect(stack._crane_pivot())
	_check(above_corner.end.y <= tilted.roof_y() - 53.9, "the release clears a tilted roof at the bottom of the swing")
	stack.reset_run(false, 0)
	var initial_height: float = stack.camera_height
	_release(stack)
	var floor: RigidBody2D = stack._falling
	var start := floor.position
	_check(is_zero_approx(floor.linear_velocity.x), "the release keeps the earlier vertical fall")
	_check(stack.score == 0 and not stack.can_accept_tap(), "release is a rigid body and locks the next tap")
	stack.drop()
	_check(stack._falling == floor, "second tap in midair cannot create another body")
	await _physics_ticks(12)
	_check(floor.position.y > start.y + 30.0 and floor.linear_velocity.y > 100.0, "gravity accelerates the intact floor")
	_check(stack.score == 0, "a floor still in the air does not score")
	await _wait_for_drop(stack)
	_check(stack.score == 1 and stack.combo == 1 and stack.direction == -1.0, "a centered floor settles as a perfect")
	_check(stack.landed.size() == 2 and stack.landed.back() == floor, "the landed body is the same one that fell")
	await _physics_ticks(10)
	_check(stack.camera_height < initial_height, "camera follows the settled tower")

	_release(stack, 70.0)
	await _wait_for_drop(stack)
	_check(stack.score == 2 and stack.combo == 0, "a balanced offset release can land")
	var top = stack.landed.back()
	var checkpoint: Transform2D = top.checkpoint
	var shape: RectangleShape2D = top.get_child(0).shape
	_check(shape.size == Vector2(460.0, 460.0), "an offset landing keeps its full square collision shape")

	stack.moving.position.x = stack.LEFT_EDGE
	stack.drop()
	var tipping_floor: RigidBody2D = stack._falling
	var peak_tilt := 0.0
	for i in 340:
		if stack._failed:
			break
		await physics_frame
		peak_tilt = maxf(peak_tilt, absf(tipping_floor.rotation))
	_check(stack._failed and stack.score == 2 and peak_tilt > 0.15, "an unsupported edge release physically tips off")
	stack.resume_after_miss()
	top = stack.landed.back()
	_check(stack.can_accept_tap() and top.transform.is_equal_approx(checkpoint), "continue restores the accepted floors")

	top.apply_central_impulse(Vector2(1600.0, -150.0) * top.mass)
	top.apply_torque_impulse(220000.0 * top.mass)
	for i in 240:
		if stack._failed:
			break
		await physics_frame
	_check(stack._failed, "a falling upper tower can end the attempt")
	stack.resume_after_miss()
	top = stack.landed.back()
	await _physics_ticks(42)
	_check(top.position.distance_to(checkpoint.origin) < 1.0 and top.linear_velocity.length() < 2.0, "continue restores a toppled floor and keeps it at rest after physics resumes")
	_release(stack)
	await _wait_for_drop(stack)
	_check(stack.score == 3 and not stack._failed, "the next floor can settle and score on a restored tower")

	stack.reset_run(false, 0)
	for i in stack.MAX_HISTORY + 3:
		_release(stack)
		await _wait_for_drop(stack)
		if stack._failed or stack.score != i + 1:
			break
	_check(stack.score == stack.MAX_HISTORY + 3, "an aligned tower remains playable in a long run")
	_check(stack.landed.size() <= stack.MAX_HISTORY and stack.landed.front().freeze and not stack.landed.back().freeze, "history stays bounded and recent floors remain physical")
	_check(stack.speed <= stack.MAX_SWING_SPEED, "crane speed stays within its cap")
	await _check_leaning_stack(stack)
	stack.queue_free()
	await process_frame


func _check_leaning_stack(stack: Node) -> void:
	stack.reset_run(false, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5012
	for i in 40:
		var top: Floor = stack.landed.back()
		var target_x: float = stack.CENTER + rng.randf_range(-42.0, 42.0)
		var aim := clampf(target_x, top.position.x - 65.0, top.position.x + 65.0)
		var cost := INF
		var release_frame := 0
		for step in ceili(TAU * 60.0 / stack.speed):
			var phase: float = stack._swing_phase + step * stack.speed / 60.0
			var x: float = stack.CENTER + sin(stack.SWING_AMPLITUDE * sin(phase)) * stack.ROPE_LENGTH
			var candidate := absf(aim - x) + step * 0.025
			if candidate < cost:
				cost = candidate
				release_frame = step
		await _physics_ticks(release_frame)
		if stack._failed:
			break
		stack.drop()
		await _wait_for_drop(stack)
		if stack.score != i + 1:
			break
	_check(stack.score == 40 and not stack._failed, "a tall stack with balanced center of gravity survives 40 timed drops")

	stack.reset_run(false, 0)
	for i in 12:
		var top: Floor = stack.landed.back()
		_release(stack, clampf(top.position.x + 70.0, stack.LEFT_EDGE + stack.BASE_WIDTH * 0.5, stack.RIGHT_EDGE - stack.BASE_WIDTH * 0.5) - top.position.x)
		await _wait_for_drop(stack)
		if stack._failed:
			break
	_check(stack._failed and stack.failure_support_floor == 0, "a persistent one-sided lean tips when its center of gravity leaves the base")


func _check_early_tipping() -> void:
	var stack := StackScene.instantiate()
	root.add_child(stack)
	for level in [Stability.Level.EASY, Stability.Level.MEDIUM, Stability.Level.HARD]:
		for offsets: Array in [[200.0, 264.0], [150.0, 230.0, 320.0], [-200.0, -264.0]]:
			stack.reset_run(false, 0, level)
			for offset: float in offsets:
				stack.moving.position.x = stack.CENTER + offset - stack.BASE_WIDTH * 0.5
				stack.drop()
				await _wait_for_drop(stack)
				if stack._failed:
					break
			_check(stack._failed and stack.failure_support_floor == 0 and stack.score == offsets.size() - 1, "difficulty %d tips when %d off-center square floors overturn the foundation" % [level, offsets.size()])
			if stack._failed and stack._falling != null:
				var debris: Floor = stack._falling
				var release_x := debris.position.x
				await _physics_ticks(14)
				_check((debris.position.x - release_x) * signf(offsets[0]) > 20.0, "the upper square falls toward the overloaded side")
		stack.reset_run(false, 0, level)
		for offset: float in [120.0, 0.0, 120.0]:
			stack.moving.position.x = stack.CENTER + offset - stack.BASE_WIDTH * 0.5
			stack.drop()
			await _wait_for_drop(stack)
		_check(stack.score == 3 and not stack._failed, "alternating offsets keep the short square tower balanced")
	stack.queue_free()
	await process_frame


func _check_joint_loads() -> void:
	var poses: Array[Transform2D] = []
	for floor_number in 161:
		poses.append(Transform2D(0.0, Vector2(0.0, -floor_number * Floor.SIZE.y)))
	var aligned := Stability.assess(poses, Floor.SIZE, Stability.Level.HARD)
	_check(is_zero_approx(aligned.utilization), "a fully aligned tall Hard tower has no eccentric load")

	# Shift floors above joint 10 so their center of gravity is eccentric, then push it past the edge.
	for i in range(11, 25):
		poses[i].origin.x += 120.0
	for i in range(25, poses.size()):
		poses[i].origin.x += 250.0
	var easy := Stability.assess(poses, Floor.SIZE, Stability.Level.EASY)
	var medium := Stability.assess(poses, Floor.SIZE, Stability.Level.MEDIUM)
	var hard := Stability.assess(poses, Floor.SIZE, Stability.Level.HARD)
	var short_poses := poses.slice(0, 25)
	var easy_short := Stability.assess(short_poses, Floor.SIZE, Stability.Level.EASY)
	_check(easy_short.support_floor <= 10 and easy_short.utilization < Stability.FAILURE_LOAD, "a sub-tower whose center of gravity is inside support stays standing")
	_check(easy.support_floor == 10 and easy.direction > 0.0 and easy.utilization >= Stability.FAILURE_LOAD, "Easy tips at joint 10 once the upper center of gravity leaves its support")
	_check(hard.utilization > medium.utilization and medium.utilization > easy.utilization, "stricter difficulties leave less margin for an eccentric center of gravity")

	for i in range(11, poses.size()):
		poses[i].origin.x = -245.0
	var left_lean := Stability.assess(poses, Floor.SIZE, Stability.Level.MEDIUM)
	_check(left_lean.support_floor == 10 and left_lean.direction < 0.0 and left_lean.utilization >= Stability.FAILURE_LOAD, "an overhanging center of gravity topples the tower toward either side")


func _check_structural_runs() -> void:
	var stack := StackScene.instantiate()
	root.add_child(stack)
	var finished: Array[int] = []
	stack.missed.connect(func(): finished.append(stack.score))
	for level in [Stability.Level.MEDIUM, Stability.Level.HARD]:
		stack.reset_run(false, 0, level)
		_release(stack, 165.0 if level == Stability.Level.MEDIUM else 102.0)
		await _wait_for_drop(stack)
		var foundation_risk: float = stack.structural_load.utilization
		_check(stack.score == 1 and foundation_risk > 0.0, "an offset drop can settle and record a weak foundation")
		if level == Stability.Level.MEDIUM:
			for i in 12:
				_release(stack)
				await _wait_for_drop(stack)
			_check(stack.score == 13 and not stack._failed and stack.structural_load.support_floor == 0, "Medium keeps a balanced offset base standing")
			await _check_load_deflection(stack)
		else:
			for i in 15:
				if stack._failed:
					break
				_release(stack, 32.0)
				await _wait_for_drop(stack)
			_check(stack._failed and stack.failure_support_floor == 0 and stack.score >= 3, "Hard collapses at the loaded base once the leaning center of gravity leaves support")
			var top: Floor = stack.landed.back()
			var checkpoint := top.checkpoint
			var score_before_continue: int = stack.score
			await _physics_ticks(30)
			var first_camera_y: float = stack.camera.position.y
			_check(stack.camera.zoom.x < 0.78 and finished.is_empty(), "the camera widens while the structural fall plays before results")
			await _physics_ticks(34)
			_check(not top.transform.is_equal_approx(checkpoint) and stack.camera.position.y > first_camera_y + 280.0, "the structure tips and the camera tracks downward with it")
			await _wait_for_ground_results(stack)
			var hit: Floor = stack._impact_body
			_check(hit != null and hit.bounds().end.y >= stack.GROUND_Y - 125.0, "a tall collapse reaches a real ground collision")
			var visible_world: Rect2 = Rect2(stack.camera.position - root.get_visible_rect().size / stack.camera.zoom * 0.5, root.get_visible_rect().size / stack.camera.zoom)
			_check(hit != null and visible_world.has_point(Vector2(hit.position.x, stack._impact_y)), "the camera includes the impact before showing results")
			_check(finished == [score_before_continue], "results are emitted once after the ground shot")
			stack.resume_after_miss()
			top = stack.landed.back()
			_check(stack.can_accept_tap() and stack.score == score_before_continue and top.transform.is_equal_approx(checkpoint) and stack._load_history.size() == stack.score + 1, "continue restores the accepted structure and drops the failed placement")
			_check(stack.camera.zoom == Vector2.ONE and not top.freeze, "continue restores the normal camera and live top floor")
			await _physics_ticks(42)
			for restored: Floor in stack.landed:
				_check(restored.position.distance_to(restored.checkpoint.origin) < 1.0 and restored.linear_velocity.length() < 2.0, "restored floor %d stays at its checkpoint after ground impacts" % restored.floor_index)
	stack.reset_run(false, 0, Stability.Level.HARD)
	for i in 150:
		var target_x: float = stack.CENTER + 12.0 * cos(i * PI / 7.0)
		_release(stack, target_x - stack.landed.back().position.x)
		await _wait_for_drop(stack)
		if stack._failed:
			break
	_check(stack.score == 150 and stack.landed.size() <= stack.MAX_HISTORY and stack._load_history.size() == 151, "Hard keeps the full load history without simulating every body in a well-balanced 150-floor run")
	stack.moving.position.x = stack.LEFT_EDGE
	stack.drop()
	await _wait_for_drop(stack)
	await _wait_for_ground_results(stack)
	_check(stack._impact_body != null and stack._impact_y == stack.GROUND_Y, "a miss at floor 150 finishes on the solid ground outside the dock")
	stack.queue_free()
	await process_frame


func _check_load_deflection(stack: Node) -> void:
	await _physics_ticks(60)
	var top: Floor = stack.landed.back()
	var roof_midpoint := Vector2(0.0, -Floor.SIZE.y * 0.5)
	_check(top._art_pose.get_rotation() > 0.012, "an off-screen foundation offset visibly leans the upper tower")
	_check((top._art_pose * roof_midpoint).distance_to(roof_midpoint) < 0.01, "the lean keeps the roof's aiming point fixed to subpixel precision")
	_release(stack)
	var kick := 0.0
	for i in 200:
		await physics_frame
		kick = maxf(kick, stack._load_lean_velocity)
		if stack.can_accept_tap() or stack._failed:
			break
	_check(stack.score == 14 and stack.combo > 0 and kick > 0.025, "a centered landing makes the preloaded tower wobble and still earns its perfect")


func _check_zones() -> void:
	var scenery := preload("res://scenes/background.tscn").instantiate()
	root.add_child(scenery)
	var painter := scenery.get_node("Scenery")
	for i in Zones.STARTS.size():
		painter.set_height(Zones.STARTS[i], false, true)
		await process_frame
		_check(painter.zone == i, "zone boundary %s" % Zones.NAMES[i])
		if i > 0:
			_check(Zones.at_score(Zones.STARTS[i] - 1) == i - 1, "pre-boundary %s" % Zones.NAMES[i])
	painter.set_height(560, false, true)
	_check(painter.zone == Zones.NEBULA and Zones.progress(Zones.NEBULA, 560) == 0.0, "nebula loop")
	painter.set_height(700, true, true)
	_check(painter.zone == 0, "classic stays in city")
	painter.set_height(200, false)
	_check(painter._blend == 0.0, "zone begins a cross-fade")
	painter._process(1.5)
	_check(painter._blend == 1.0, "cross-fade completes")
	scenery.queue_free()
	await process_frame


func _check_ui() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	_check(game.view == game.View.MENU and _find_button(game, "Play · Journey to Space").is_visible_in_tree(), "main menu opens")
	_click_button(game, "Settings")
	_check(_find_button(game, "Done").is_visible_in_tree(), "settings card opens")
	_click_button(game, "Done")
	_click_button(game, "Hard")
	_check(_find_button(game, "Hard").button_pressed and root.get_node("SaveManager").difficulty() == Stability.Level.HARD, "difficulty buttons select and save the level")
	_click_button(game, "Easy")
	_click_button(game, "Play · Journey to Space")
	_check(game.view == game.View.RUN, "play enters a run")
	game.stack.moving.position.x = game.stack.landed.back().position.x - game.stack.BASE_WIDTH * 0.5
	_click_at(Vector2(540, 1030))
	var falling: RigidBody2D = game.stack._falling
	_check(falling != null and game.stack.score == 0, "a playfield click releases a floor without scoring early")
	_click_at(Vector2(540, 1030))
	_check(game.stack._falling == falling, "extra playfield clicks leave the airborne floor alone")
	await _physics_ticks(8)

	_click_button(game, "II")
	_check(game.view == game.View.PAUSE and not game.stack.can_process(), "HUD pause disables the stack")
	var paused_at := falling.position
	await _physics_ticks(12)
	_check(falling.position.is_equal_approx(paused_at), "pause stops a falling body in midair")
	_click_button(game, "Resume")
	await _wait_for_drop(game.stack)
	_check(game.view == game.View.RUN and game.stack.score == 1, "the same floor lands and scores after resume")

	game.stack.moving.position.x = game.stack.LEFT_EDGE
	game.stack.drop()
	await _wait_for_drop(game.stack)
	_check(game.view == game.View.RUN and not game.stack.can_accept_tap(), "a missed floor gets its own brief camera shot")
	await _wait_for_ground_results(game.stack)
	_check(game.view == game.View.OVER and _find_button(game, "Retry").is_visible_in_tree(), "falling off shows results")
	await process_frame
	_click_button(game, "Continue (watch ad)")
	await process_frame
	_check(game.view == game.View.RUN and game.stack.score == 1 and game.stack.can_accept_tap(), "continue restores the run at its score")
	game.stack.moving.position.x = game.stack.LEFT_EDGE
	game.stack.drop()
	await _wait_for_drop(game.stack)
	await _wait_for_ground_results(game.stack)
	_check(game.view == game.View.OVER and not _find_button(game, "Continue (watch ad)").is_visible_in_tree(), "continue is single-use")
	_click_button(game, "Retry")
	_check(game.view == game.View.RUN and game.stack.camera.zoom == Vector2.ONE, "retry opens at normal zoom")
	game.queue_free()
	await process_frame


func _check_saves(saves: Node) -> void:
	saves.set_setting(&"sound", false)
	var daily := saves.record_result(&"daily", "2026-11-25", 19) as Dictionary
	_check(daily.new_best and daily.interstitial_due, "third game over is due for an interstitial")
	saves.record_result(&"daily", "2026-11-25", 5)
	saves.record_result(&"daily", "2026-11-26", 7)
	saves.record_result(&"classic", "", 42)
	saves.record_result(&"classic", "", 4, Stability.Level.HARD)
	saves.record_result(&"daily", "2026-11-25", 8, Stability.Level.MEDIUM)
	saves.set_difficulty(Stability.Level.MEDIUM)
	saves.load_profile()
	_check(not saves.setting(&"sound") and saves.setting(&"music"), "settings reload from ConfigFile")
	_check(saves.best(&"classic") == 42 and saves.best(&"endless") == 1, "classic and endless bests reload independently")
	_check(saves.best(&"daily", "2026-11-25") == 19 and saves.best(&"daily", "2026-11-26") == 7, "daily bests stay distinct across dates")
	_check(saves.best(&"classic", "", Stability.Level.HARD) == 4 and saves.best(&"daily", "2026-11-25", Stability.Level.MEDIUM) == 8 and saves.difficulty() == Stability.Level.MEDIUM, "difficulty and its separate scores reload from the profile")


func _check_modes() -> void:
	var state := root.get_node("GameState")
	var stack := StackScene.instantiate()
	root.add_child(stack)
	var today: int = state.daily_seed("2026-11-25")
	var tomorrow: int = state.daily_seed("2026-11-26")
	var first := await _daily_approaches(stack, today)
	_check(first == await _daily_approaches(stack, today), "same UTC date reproduces approaches and speeds")
	_check(first != await _daily_approaches(stack, tomorrow), "different UTC dates change the daily pattern")
	stack.reset_run(true, today)
	var approach: Rect2 = stack.moving
	var speed: float = stack.speed
	stack.resume_after_miss()
	_check(stack.moving == approach and stack.speed == speed, "reward reuses this Daily approach")
	state.begin(&"classic", "2026-11-25")
	state.update_stack(500, 4)
	_check(state.zone == 0 and state.score == 500 and state.combo == 4, "classic holds the city across all milestones")
	state.begin(&"endless", "2026-11-25")
	_check(state.update_stack(200, 0) and state.zone == 3, "endless reaches Space at block 200")
	stack.queue_free()
	await process_frame


func _daily_approaches(stack: Node, seed_value: int) -> Array[Vector3]:
	var approaches: Array[Vector3] = []
	stack.reset_run(true, seed_value)
	for i in 4:
		approaches.append(Vector3(stack._spawn_phase, stack.speed, stack.direction))
		_release(stack)
		await _wait_for_drop(stack)
		if stack._failed:
			break
	return approaches


func _release(stack: Node, offset := 0.0) -> void:
	stack.moving.position.x = stack.landed.back().position.x - stack.BASE_WIDTH * 0.5 + offset
	stack.drop()


func _wait_for_drop(stack: Node) -> void:
	for i in 340:
		if stack.can_accept_tap() or stack._failed:
			return
		await physics_frame
	_check(false, "drop resolves within the physics time limit")


func _wait_for_ground_results(stack: Node) -> void:
	var saw_impact := false
	for i in 300:
		if stack._fall_shot == stack.FallShot.IMPACT:
			saw_impact = true
		if stack._fall_shot == stack.FallShot.DONE:
			_check(saw_impact, "the impact plays before game over")
			return
		await physics_frame
	var lead: Floor = stack._lowest_debris()
	_check(false, "the ground shot finishes within five seconds (phase %s, floor at %s, velocity %s, contacts %d)" % [stack._fall_shot, lead.position, lead.linear_velocity, lead.get_colliding_bodies().size()])


func _physics_ticks(ticks: int) -> void:
	for i in ticks:
		await physics_frame


func _find_button(parent: Node, title: String) -> Button:
	for candidate in parent.find_children("*", "Button", true, false):
		if candidate.text == title and candidate.is_visible_in_tree():
			return candidate
	for candidate in parent.find_children("*", "Button", true, false):
		if candidate.text == title:
			return candidate
	return null


func _click_button(parent: Node, title: String) -> void:
	var button := _find_button(parent, title)
	_click_at(button.get_global_rect().get_center())


func _click_at(position: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.global_position = position
		event.pressed = pressed
		root.push_input(event, true)


func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error("Smoke check failed: " + description)
