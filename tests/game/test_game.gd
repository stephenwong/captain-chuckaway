extends GutTest
## Drives the real practice scene with touches and simulated play.

const SEED: int = 1101

var game: Game
var buzzes: Array[int]


func before_each() -> void:
	Game.pile_seed = SEED
	Effects.shake_on = true
	Effects.vibration_on = true
	buzzes = []
	_start_game()


func after_each() -> void:
	Engine.time_scale = 1.0


func after_all() -> void:
	Game.pile_seed = 0
	Effects.shake_on = true
	Effects.vibration_on = true


func test_a_tap_uses_exactly_one_tap_even_when_repeated() -> void:
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.TAPS)
	var before: int = game.pile.pieces().size()
	var group: Array = game.groups[0]
	game.tap(group)
	game.tap(group)
	game.tap(game.groups[-1])
	await _wait_for_turn()
	assert_eq(game.run.taps_left, Game.TAPS - 1)
	assert_lte(game.pile.pieces().size(), before - group.size())


func test_a_finger_lights_a_group_and_lifting_implodes_it() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(at, true)
	assert_gt(_count(JunkBody.Look.CHOSEN), 2)
	assert_eq(game.state, Game.State.READY, "nothing goes off until the finger lifts")
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)
	assert_eq(game.run.taps_left, Game.TAPS - 1)


func test_pressing_a_group_points_an_arrow_the_way_the_core_is_pulled() -> void:
	await _wait_for_turn()
	var arrow: PullArrow = game.get_node("%PullArrow")
	assert_false(arrow.visible)
	var shown: int = 0
	for group: Array in game.groups:
		game._press(group)
		var pull: Vector3 = Pull.on_core(game.pile.core.position, game.pile.places(group))
		assert_eq(arrow.visible, not pull.is_zero_approx())
		if arrow.visible:
			shown += 1
			assert_almost_eq(arrow.basis.y.normalized(), pull.normalized(), Vector3.ONE * 0.01)
	assert_gt(shown, 0)
	game._press([])
	assert_false(arrow.visible, "sliding away hides it")


func test_a_core_stuck_for_two_turns_gets_a_free_rescue() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	var types: Array[JunkType] = JunkType.load_all()
	# Mixed junk over the hatch, and a ready group high above that cannot help.
	for i: int in 4:
		_add_frozen(types[i], Vector3(-0.4 + 0.8 * (i % 2), 0.5, -0.4 + 0.8 * floorf(i / 2.0)))
	for i: int in 3:
		_add_frozen(types[4], Vector3(-1.4 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(1.4, 1.2, 0)
	game._settle()
	await _wait_for_turn()
	assert_eq(game.groups.size(), 1, "one stuck turn is not enough")
	game._settle()
	await _wait_for_turn()
	assert_eq(game.groups.size(), 2)
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.TAPS, "a rescue is free")
	assert_eq((game.get_node("%BannerTitle") as Label).text, "Core stuck!")
	assert_string_contains((game.get_node("%BannerReason") as Label).text, "Tap the flashing")
	assert_true(game.groups.any(func(group: Array) -> bool:
		return Rescue.helps(game.pile.core.position, game.pile.places(group))))


func test_a_chain_says_what_came_together() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	game.pile.core.freeze = true
	game._waiting.clear()
	for i: int in 5:
		_add_frozen(load("res://game/junk/ball.tres"), Vector3(-1.4 + i * 0.7, 3.0, 0))
	for i: int in 4:
		_add_frozen(load("res://game/junk/crate.tres"), Vector3(-1.4 + i * 0.7, 1.2, 0))
	game.run.tap()
	game._resolve(0.0)
	assert_eq(game.run.chain, 2, "new matches must go off by themselves")
	await wait_physics_frames(15)
	assert_eq((game.get_node("%BannerTitle") as Label).text, "x2")
	assert_eq((game.get_node("%BannerReason") as Label).text, "5 balls came together!")
	assert_almost_eq((game.get_node("%Banner") as Control).modulate.a, 1.0, 0.01)


func test_rescues_stop_after_three_tries() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	var ball: JunkType = load("res://game/junk/ball.tres")
	var crate: JunkType = load("res://game/junk/crate.tres")
	# Pieces that change are moved far apart, so no rescue can ever work.
	var moved: Array[int] = [0]
	game.pile.child_entered_tree.connect(func(body: JunkBody) -> void:
		body.freeze = true
		moved[0] += 1
		body.position = Vector3(50.0 * moved[0], 0, 0))
	# Five sets over the hatch, too far apart to touch: a crate and two balls in each.
	for height: int in 5:
		for piece: Array in [[crate, Vector3.ZERO], [ball, Vector3(-0.8, 0, 0)], [ball, Vector3(0, 0, 0.8)]]:
			_add_still(piece[0], piece[1] + Vector3(0, 1.0 - height * 2.0, 0))
	for i: int in 3:
		_add_still(ball, Vector3(-1.4 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(0, 1.2, 0)
	for turn: int in Rescue.STUCK_TURNS:
		game._settle()
		await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_eq(game._rescues, Rescue.MAX_TRIES)
	assert_eq((game.get_node("%BannerTitle") as Label).text, "", "a failed rescue promises nothing")


func test_a_rescued_match_flashes_until_a_tap() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	# One group over the hatch, and another high above that cannot help.
	for i: int in 3:
		_add_frozen(load("res://game/junk/ball.tres"), Vector3(-0.7 + i * 0.7, 0.5, 0))
		_add_frozen(load("res://game/junk/crate.tres"), Vector3(-0.7 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(0, 1.3, 0)
	await wait_physics_frames(2)
	game._find_groups()
	game._is_rescuing = true
	game._show_rescue()
	var banner: Control = game.get_node("%Banner")
	var flashing: Array = game.pile.pieces().filter(func(body: JunkBody) -> bool: return body._flash != null)
	assert_eq(flashing.size(), 3)
	var body: JunkBody = flashing[0]
	var mesh: MeshInstance3D = body.model.get_child(0)
	await wait_seconds(0.1)
	assert_gt(body.model.scale.x, 1.05)
	assert_eq(banner.modulate.a, 1.0)
	var others: Array = game.groups.filter(func(group: Array) -> bool: return body.id not in group)
	game._press(others[0])
	assert_not_null(mesh.material_overlay, "pressing another group must not stop it")
	assert_true(body._flash.is_valid())
	game.tap(others[0])
	assert_eq(banner.modulate.a, 0.0, "a tap clears the message")
	assert_null(mesh.material_overlay)
	await wait_seconds(0.1)
	assert_eq(body.model.scale, Vector3.ONE, "a tap stops the flash")
	body.flash()
	body.swell(0.1)
	assert_false(body._flash.is_valid(), "going off must stop the flash")


func test_a_rescue_that_makes_no_match_tries_again() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	var ball: JunkType = load("res://game/junk/ball.tres")
	var crate: JunkType = load("res://game/junk/crate.tres")
	var sofa: JunkType = load("res://game/junk/sofa.tres")
	# Hold changed pieces still too, so they cannot roll back together.
	game.pile.child_entered_tree.connect(func(body: JunkBody) -> void: body.freeze = true)
	# Two sofas reach the ball, but once they turn into balls they no longer touch it.
	_add_frozen(ball, Vector3(0, 0.3, 0))
	_add_frozen(sofa, Vector3(-1.09, 0.3, 0))
	_add_frozen(sofa, Vector3(0, 0.3, 1.09), PI / 2.0)
	# These still touch after the change.
	_add_frozen(crate, Vector3(0, 1.4, 0))
	_add_frozen(ball, Vector3(-0.8, 1.4, 0))
	_add_frozen(ball, Vector3(0, 1.4, 0.8))
	# A ready group that cannot help, so the pile is not shaken.
	for i: int in 3:
		_add_frozen(sofa, Vector3(-1.4 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(1.4, 1.2, 0)
	for turn: int in Rescue.STUCK_TURNS:
		assert_eq(_count_kind(ball), 3, "no rescue yet")
		game._settle()
		await _wait_for_turn()
	assert_eq(_count_kind(sofa), 3, "the first try changed the two low sofas")
	assert_true(game.groups.any(func(group: Array) -> bool:
		return Rescue.helps(game.pile.core.position, game.pile.places(group))))
	assert_eq(game.run.taps_left, Game.TAPS)


func test_a_drag_turns_the_view_and_never_taps() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	var view: Transform3D = game.camera.transform
	_touch(at, true)
	_drag(at, Vector2(20, 0))
	assert_eq(game.camera.transform, view, "a small slip is still a tap")
	_drag(at, Vector2(20, 0))
	assert_ne(game.camera.transform, view)
	assert_eq(_count(JunkBody.Look.CHOSEN), 0)
	_touch(at, false)
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.TAPS)


func test_a_second_finger_is_ignored() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(Vector2(5, 900), true)
	_touch(at, true, 1)
	_touch(at, false, 1)
	assert_eq(game.run.taps_left, Game.TAPS)
	_touch(Vector2(5, 900), false)
	assert_eq(game.run.taps_left, Game.TAPS)


func test_tapping_dull_junk_explains_and_costs_nothing() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(false)
	_touch(at, true)
	_touch(at, false)
	assert_eq(game.run.taps_left, Game.TAPS)
	assert_string_contains((game.get_node("%Message") as Label).text, "matching piece")


func test_the_open_menu_blocks_taps() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	(game.get_node("%OpenMenu") as Button).pressed.emit()
	await wait_process_frames(2)
	var event := InputEventScreenTouch.new()
	event.position = at
	for is_down: bool in [true, false]:
		event = event.duplicate()
		event.pressed = is_down
		get_viewport().push_input(event)
	assert_eq(game.run.taps_left, Game.TAPS)


func test_random_play_always_finishes() -> void:
	for number: int in 4:
		if number > 0:
			game.free()
			Game.pile_seed = SEED + number
			_start_game()
		seed(number)
		await _play_until_over()
		assert_eq(game.state, Game.State.OVER)
		assert_true(game.run.is_over())
		assert_between(game.run.taps_left, 0, Game.TAPS)


func test_shakes_stop_after_three_in_a_row() -> void:
	await _wait_for_turn()
	# Two pieces can never make a group, so no shake can help.
	for body: JunkBody in game.pile.pieces().slice(2):
		body.free()
	game.pile.core.freeze = true
	game._settle()
	await _wait_for_turn()
	assert_eq(game.state, Game.State.OVER)
	assert_false(game.run.won)
	assert_eq(buzzes.count(120), LevelRun.MAX_SHAKES)


func test_the_last_resort_makes_a_match() -> void:
	await _wait_for_turn()
	var types: Array[JunkType] = JunkType.load_all()
	for body: JunkBody in game.pile.pieces():
		body.free()
	for i: int in 5:
		game.pile.add(types[i], Transform3D(Basis.IDENTITY, Vector3(i % 2 * 0.9, 1.0 + i * 0.8, 0)))
	game.pile.core.freeze = true
	game._settle()
	for frame: int in 1200:
		await wait_physics_frames(1)
		if game.pile.kinds().values().count(game.pile.kinds().values()[0]) == 5:
			break
	assert_eq(game.pile.kinds().values().count(game.pile.kinds().values()[0]), 5)


func test_a_core_falling_after_the_last_tap_still_wins() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	game.run.taps_left = 0
	game.pile.core.position = Vector3(0, 20, 0)
	game.pile.core.gravity_scale = 0.12
	game.pile.core.linear_velocity = Vector3(0, -3, 0)
	game._settle()
	await wait_physics_frames(155)
	assert_eq(game.state, Game.State.LAST_FALL, "it must wait for the falling core")
	await _wait_for_turn()
	assert_true(game.run.won)


func test_a_core_that_never_lands_loses_after_the_last_tap() -> void:
	Engine.time_scale = 4.0
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	game.run.taps_left = 0
	game.pile.core.position = Vector3(0, 100, 0)
	game.pile.core.gravity_scale = 0.0
	game.pile.core.linear_velocity = Vector3(0, -1, 0)
	game._settle()
	await _wait_for_turn()
	assert_eq(game.state, Game.State.OVER)
	assert_false(game.run.won)


func test_winning_ends_slow_motion_and_shows_the_result() -> void:
	await _wait_for_turn()
	_drop_core()
	await wait_physics_frames(3)
	assert_true(game.run.won)
	assert_lt(Engine.time_scale, 1.0)
	await wait_for_signal(game.get_node("%Finale").finished, 5.0)
	assert_eq(Engine.time_scale, 1.0)
	assert_true((game.get_node("%Result") as Control).visible)
	assert_eq((game.get_node("%ResultTitle") as Label).text, "Core out!")


func test_a_win_hides_the_arrow_even_with_a_finger_down() -> void:
	await _wait_for_turn()
	var arrow: PullArrow = game.get_node("%PullArrow")
	for group: Array in game.groups:
		game._press(group)
		if arrow.visible:
			break
	assert_true(arrow.visible)
	_drop_core()
	await wait_physics_frames(3)
	assert_true(game.run.won)
	assert_false(arrow.visible)


func test_a_win_during_the_swell_stops_the_implosion() -> void:
	await _wait_for_turn()
	var before: int = game.pile.pieces().size()
	game.tap(game.groups[0])
	assert_eq(game.state, Game.State.IMPLODING)
	_drop_core()
	await wait_physics_frames(15)
	assert_true(game.run.won)
	assert_eq(game.state, Game.State.OVER)
	assert_eq(game.pile.pieces().size(), before, "the group must not go off after the win")


func test_a_quick_second_chain_marker_stays_bright() -> void:
	var marker: Control = game.get_node("%Banner")
	game.hud.show_chain(2, "")
	await wait_seconds(1.0)
	game.hud.show_chain(3, "")
	await wait_seconds(1.0)
	assert_almost_eq(marker.modulate.a, 1.0, 0.01)
	await wait_seconds(1.0)
	assert_almost_eq(marker.modulate.a, 0.0, 0.01)


func test_leaving_during_the_finale_ends_slow_motion() -> void:
	await _wait_for_turn()
	_drop_core()
	await wait_physics_frames(3)
	assert_lt(Engine.time_scale, 1.0)
	game.free()
	assert_eq(Engine.time_scale, 1.0)
	_start_game()


func test_switches_stop_shake_and_vibration() -> void:
	game.hud.shake_toggled.emit()
	game.hud.vibration_toggled.emit()
	game.effects.implosion_finished(5, 3)
	game.effects.pile_shaken()
	await wait_process_frames(2)
	assert_eq(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)
	assert_eq(buzzes, [] as Array[int])
	game.hud.shake_toggled.emit()
	game.hud.vibration_toggled.emit()
	game.effects.implosion_finished(5, 3)
	await wait_process_frames(2)
	assert_ne(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)
	assert_eq(buzzes.size(), 1)


func test_effects_clean_up_after_themselves() -> void:
	var before: int = game.effects.get_child_count()
	game.effects.blast(Vector3.UP, Color.RED, 5)
	assert_gt(game.effects.get_child_count(), before)
	await wait_seconds(1.5)
	assert_eq(game.effects.get_child_count(), before)


func _start_game() -> void:
	game = (load("res://game/game.tscn") as PackedScene).instantiate()
	add_child_autofree(game)
	game.effects.vibrate = func(milliseconds: int) -> void: buzzes.append(milliseconds)


func _wait_for_turn() -> void:
	for frame: int in 2400:
		if game.state in [Game.State.READY, Game.State.OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func _play_until_over() -> void:
	for turn: int in Game.TAPS + 1:
		Engine.time_scale = 4.0
		await _wait_for_turn()
		if game.state == Game.State.OVER:
			return
		game.tap(game.groups.pick_random())


func _add_frozen(type: JunkType, at: Vector3, turn: float = 0.0) -> void:
	game.pile.add(type, Transform3D(Basis(Vector3.UP, turn), at)).freeze = true


## Adds a piece that stays put even when the test moves new pieces away.
func _add_still(type: JunkType, at: Vector3) -> void:
	var body: JunkBody = game.pile.add(type, Transform3D.IDENTITY)
	body.freeze = true
	body.position = at


func _count_kind(type: JunkType) -> int:
	return game.pile.pieces().filter(func(body: JunkBody) -> bool: return body.type == type).size()


func _drop_core() -> void:
	game.pile.core.position = Vector3(0, -0.2, 0)
	game.pile.core.reset_physics_interpolation()


## A screen position where a tappable, or a dull, piece is in front.
func _find_on_screen(tappable: bool) -> Vector2:
	for body: JunkBody in game.pile.pieces():
		var at: Vector2 = game.camera.unproject_position(body.global_position)
		var front: JunkBody = game.camera._piece_at(at)
		if front != null and (front.look == JunkBody.Look.READY) == tappable:
			return at
	fail_test("no such piece in view")
	return Vector2.ZERO


func _count(look: JunkBody.Look) -> int:
	return game.pile.pieces().filter(func(body: JunkBody) -> bool: return body.look == look).size()


func _touch(at: Vector2, is_down: bool, finger: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = is_down
	event.index = finger
	game.camera._unhandled_input(event)


func _drag(at: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at + by
	event.relative = by
	game.camera._unhandled_input(event)
