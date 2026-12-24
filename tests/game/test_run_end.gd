extends GutTest
## Overflow warning, menu, comfort settings and result screen.

var game: Game


func before_each() -> void:
	_reset()
	game = load("res://game/game.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(2)


func after_all() -> void:
	_reset()


func test_warning_starts_just_over_a_crate_below_the_rim() -> void:
	assert_false(TurnRules.is_near_rim(4.6))
	assert_true(TurnRules.is_near_rim(4.75))


func test_warning_shows_while_the_pile_is_high_and_clears_afterwards() -> void:
	assert_false(game.hold.is_warning())
	for i: int in 4:
		_add_crate(0.6 + i * 1.2)
	await _settle()
	assert_true(game.hold.is_warning())
	assert_true((game.hud.get_node("%Warning") as Label).visible)
	game.pile.crush(game.pile.bodies())
	await _settle()
	assert_false(game.hold.is_warning())
	assert_false((game.hud.get_node("%Warning") as Label).visible)


func test_result_screen_shows_this_run_and_the_session_best() -> void:
	Game.best_scrap = 100
	game.score.crush([30])
	await _overflow()
	var results: Control = game.hud.get_node("%Results")
	assert_true(results.visible)
	var text: String = (game.hud.get_node("%ResultText") as Label).text
	assert_string_contains(text, "Scrap 30")
	assert_string_contains(text, "Best chain x1")
	assert_string_contains(text, "Best score 100")
	assert_eq(Game.best_scrap, 100)
	assert_false((game.hud.get_node("%NewBest") as Label).visible)


func test_beating_the_session_best_is_kept_and_celebrated() -> void:
	Game.best_scrap = 100
	game.score.crush([130])
	await _overflow()
	assert_eq(Game.best_scrap, 130)
	assert_true((game.hud.get_node("%NewBest") as Label).visible)


func test_a_run_with_no_scrap_is_not_a_new_best() -> void:
	await _overflow()
	assert_false((game.hud.get_node("%NewBest") as Label).visible)


func test_comfort_buttons_switch_shake_and_vibration() -> void:
	var shake: Button = game.hud.get_node("%Shake")
	var vibration: Button = game.hud.get_node("%Vibration")
	assert_eq(shake.text, "Shake on")
	shake.pressed.emit()
	vibration.pressed.emit()
	assert_false(Feedback.shake_on)
	assert_false(Feedback.vibration_on)
	assert_eq(shake.text, "Shake off")
	assert_eq(vibration.text, "Vibration off")


func test_open_menu_blocks_the_game_behind_it() -> void:
	var menu: Control = game.hud.get_node("%Menu")
	assert_false(menu.visible)
	(game.hud.get_node("%OpenMenu") as Button).pressed.emit()
	assert_true(menu.visible)
	await wait_process_frames(2)
	var start: Vector3 = game.held.position
	var from: Vector2 = Vector2(20, 400)
	_touch(from, true)
	_drag(from, Vector2(300, 0))
	_touch(from + Vector2(300, 0), false)
	assert_eq(game.camera.view, 0, "a swipe behind the menu must not turn the view")
	assert_eq(game.held.position, start)
	(game.hud.get_node("%CloseMenu") as Button).pressed.emit()
	await wait_process_frames(2)
	_touch(from, true)
	_drag(from, Vector2(300, 0))
	_touch(from + Vector2(300, 0), false)
	assert_ne(game.camera.view, 0, "the same swipe works once the menu is closed")


func _reset() -> void:
	Game.crushing_on = true
	Game.best_scrap = 0
	Feedback.shake_on = true
	Feedback.vibration_on = true


func _add_crate(height: float) -> void:
	var crate: JunkType = load("res://game/junk/cargo_crate.tres")
	game.pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(0, height, 0)))


func _overflow() -> void:
	for i: int in 6:
		_add_crate(0.6 + i * 1.2)
	await _settle()
	assert_eq(game.state, Game.State.GAME_OVER)


func _settle() -> void:
	game.start_settling()
	for i: int in 1800:
		if game.state in [Game.State.PLACING, Game.State.GAME_OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _drag(at: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at + by
	event.relative = by
	get_viewport().push_input(event, true)
