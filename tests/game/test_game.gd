extends PlayTest
## Taps, turns and chains on the real pile screen, driven with touches and simulated play.


func test_a_tap_uses_exactly_one_tap_even_when_repeated() -> void:
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.taps)
	var before: int = game.pile.pieces().size()
	var group: Array = game.groups[0]
	game.tap(group)
	game.tap(group)
	game.tap(game.groups[-1])
	await _wait_for_turn()
	assert_eq(game.run.taps_left, Game.taps - 1)
	assert_lte(game.pile.pieces().size(), before - group.size())


func test_a_finger_lights_a_group_and_lifting_implodes_it() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(at, true)
	assert_gt(_count(JunkBody.Look.CHOSEN), 2)
	assert_eq(game.state, Game.State.READY, "nothing goes off until the finger lifts")
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)
	assert_eq(game.run.taps_left, Game.taps - 1)


func test_pressing_a_group_points_an_arrow_the_way_the_core_is_pulled() -> void:
	await _wait_for_turn()
	var arrow: PullArrow = game.get_node("%PullArrow")
	assert_false(arrow.visible)
	var shown: int = 0
	for group: Array in game.groups:
		game._finger.press(group)
		var pull: Vector3 = Pull.on_core(game.pile.core.position, game.pile.places(group))
		assert_eq(arrow.visible, not pull.is_zero_approx())
		if arrow.visible:
			shown += 1
			assert_almost_eq(arrow.basis.y.normalized(), pull.normalized(), Vector3.ONE * 0.01)
	assert_gt(shown, 0)
	game._finger.press([])
	assert_false(arrow.visible, "sliding away hides it")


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
	assert_eq((game.get_node("%BannerReason") as Label).text, "5 helmets came together!")
	assert_almost_eq((game.get_node("%Banner") as Control).modulate.a, 1.0, 0.01)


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
	assert_eq(game.run.taps_left, Game.taps)


func test_a_second_finger_is_ignored() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(Vector2(5, 900), true)
	_touch(at, true, 1)
	_touch(at, false, 1)
	assert_eq(game.run.taps_left, Game.taps)
	_touch(Vector2(5, 900), false)
	assert_eq(game.run.taps_left, Game.taps)


func test_tapping_dull_junk_explains_and_costs_nothing() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(false)
	_touch(at, true)
	_touch(at, false)
	assert_eq(game.run.taps_left, Game.taps)
	assert_string_contains((game.get_node("%Message") as Label).text, "You need 3 touching!")


func test_the_open_menu_blocks_taps() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	press(game, "%OpenMenu")
	await wait_process_frames(2)
	tap(game, at)
	assert_eq(game.run.taps_left, Game.taps)


func test_the_open_menu_stops_the_game_until_it_closes() -> void:
	await _wait_for_turn()
	press(game, "%OpenMenu")
	assert_true(get_tree().paused)
	press(game, "%CloseMenu")
	assert_false(get_tree().paused)
	press(game, "%OpenMenu")
	game.free()
	assert_false(get_tree().paused, "leaving must not freeze the next screen")


func test_a_finger_already_down_when_the_pile_settles_still_counts() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	game.state = Game.State.SETTLING
	_touch(at, true)
	assert_eq(_count(JunkBody.Look.CHOSEN), 0)
	game._next_turn(0.0)
	assert_gt(_count(JunkBody.Look.CHOSEN), 2)
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)


func test_a_trembling_finger_does_not_cancel_a_tap() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(at, true)
	for tremor: int in 30:
		_drag(at, Vector2(2.0 if tremor % 2 == 0 else -2.0, 0))
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)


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
		assert_between(game.run.taps_left, 0, Game.taps)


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


func test_the_core_leaving_lets_the_turn_finish_then_wins() -> void:
	await _wait_for_turn()
	var before: int = game.pile.pieces().size()
	game.tap(game.groups[0])
	_drop_core()
	await wait_physics_frames(3)
	assert_true(game.run.won)
	assert_eq(game.state, Game.State.IMPLODING)
	await _wait_for_turn()
	assert_eq(game.state, Game.State.OVER)
	assert_lt(game.pile.pieces().size(), before)
	await wait_for_signal(game.get_node("%Finale").finished, 5.0)
	assert_true((game.get_node("%Result") as Control).visible)
	assert_eq((game.get_node("%ResultTitle") as Label).text, "Core out!")


func test_a_quick_second_chain_marker_stays_bright() -> void:
	var marker: Control = game.get_node("%Banner")
	game.hud.show_chain(2, "")
	await wait_seconds(1.0)
	game.hud.show_chain(3, "")
	await wait_seconds(1.0)
	assert_almost_eq(marker.modulate.a, 1.0, 0.01)
	await wait_seconds(1.0)
	assert_almost_eq(marker.modulate.a, 0.0, 0.01)


func test_switches_stop_shake_and_vibration() -> void:
	Settings.shake_on = false
	Settings.vibration_on = false
	game.effects.implosion_finished(5, 3)
	game.effects.pile_shaken()
	await wait_process_frames(2)
	assert_eq(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)
	assert_eq(buzzes, [] as Array[int])
	Settings.shake_on = true
	Settings.vibration_on = true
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


func test_the_rest_of_the_pile_steps_back_while_a_group_is_held() -> void:
	await _start_game()
	await _wait_for_turn()
	var paint: ShaderMaterial = load("res://game/junk/look/toy.tres")
	assert_eq(float(paint.get_shader_parameter(&"hush")), 0.0)
	game._finger.press(game.groups[0])
	await wait_seconds(0.3)
	assert_almost_eq(float(paint.get_shader_parameter(&"hush")), 1.0, 0.001)
	game._finger.press([])
	await wait_seconds(0.4)
	assert_almost_eq(float(paint.get_shader_parameter(&"hush")), 0.0, 0.001)


## A screen position where a tappable, or a dull, piece is in front.
func _find_on_screen(tappable: bool) -> Vector2:
	for body: JunkBody in game.pile.pieces():
		var at: Vector2 = game.camera.unproject_position(body.global_position)
		var front: JunkBody = game.camera.piece_at(at)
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
