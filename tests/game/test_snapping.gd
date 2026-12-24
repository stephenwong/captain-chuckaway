extends GutTest
## Pieces slide flush against a close wall or object when a finger lifts or a piece turns.

var game: Game
var crate: JunkType


func before_each() -> void:
	Game.crushing_on = false
	game = load("res://game/game.tscn").instantiate()
	add_child_autofree(game)
	crate = load("res://game/junk/cargo_crate.tres")
	game.held.show_type(crate)
	await wait_physics_frames(2)


func after_all() -> void:
	Game.crushing_on = true


func test_snaps_to_a_close_wall() -> void:
	_place(Vector2(1.15, 0))
	assert_almost_eq(game.held.position.x, 1.4, 0.03)
	assert_almost_eq(game.held.position.z, 0.0, 0.001, "nothing is close on this axis")


func test_snaps_into_a_corner() -> void:
	_place(Vector2(-1.2, 1.2))
	assert_almost_eq(game.held.position.x, -1.4, 0.03)
	assert_almost_eq(game.held.position.z, 1.4, 0.03)


func test_does_not_snap_from_far_away() -> void:
	_place(Vector2(0.5, -0.5))
	assert_almost_eq(game.held.position.x, 0.5, 0.001)
	assert_almost_eq(game.held.position.z, -0.5, 0.001)


func test_snaps_beside_a_dropped_piece_and_lands_flush() -> void:
	game.pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(-1.38, 0.6, 0)))
	await wait_physics_frames(30)
	_place(Vector2(0.05, 0))
	assert_almost_eq(game.held.position.x, -0.18, 0.03)
	game.hud.drop_pressed.emit()
	await wait_seconds(2.5)
	var second: JunkBody = game.pile.bodies()[1]
	assert_almost_eq(second.global_position, Vector3(-0.18, 0.6, 0), Vector3.ONE * 0.05)


func test_falls_past_a_flush_stack_onto_the_outline() -> void:
	for level: int in 4:
		game.pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(-1.39, 0.59 + level * 1.18, 0)))
	await wait_physics_frames(60)
	_place(Vector2(0.05, 0))
	var goal: Vector3 = game.held.outline.global_position
	game.hud.drop_pressed.emit()
	await _wait_for_turn()
	var fallen: JunkBody = game.pile.bodies()[4]
	assert_almost_eq(fallen.global_position, goal, Vector3.ONE * 0.03)
	assert_gt(fallen.global_basis.y.y, 0.999, "it must land flat")


func test_controls_do_nothing_during_the_fall() -> void:
	game.hud.drop_pressed.emit()
	await wait_physics_frames(5)
	var turn: Basis = game.held.turn
	var at: Vector3 = game.held.position
	game.hud.tip_pressed.emit()
	game.hud.spin_pressed.emit()
	assert_eq(game.held.turn, turn)
	assert_eq(Vector2(game.held.position.x, game.held.position.z), Vector2(at.x, at.z))
	assert_eq(game.state, Game.State.FALLING)


func test_ignores_junk_below_the_landing_height() -> void:
	# The piece lands on top of the wide layer, so its sides must not attract it.
	var slab: JunkType = load("res://game/junk/battery_pack.tres")
	game.pile.add(slab, Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)))
	await wait_physics_frames(30)
	_place(Vector2(0.1, 0.1))
	assert_almost_eq(game.held.position.x, 0.1, 0.001)


func test_turning_beside_a_wall_stays_flush() -> void:
	game.held.show_type(load("res://game/junk/battery_pack.tres"))
	_place(Vector2(9, 0))
	game.hud.spin_pressed.emit()
	assert_almost_eq(game.held.position.x, 1.4, 0.03)


func test_lifting_a_finger_snaps() -> void:
	game.held.slide(Vector2(1.15, 0))
	var at: Vector2 = game.camera.unproject_position(game.held.position)
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = pressed
		get_viewport().push_input(event, true)
	assert_almost_eq(game.held.position.x, 1.4, 0.03)


func _place(at: Vector2) -> void:
	game.held.slide(at - Vector2(game.held.position.x, game.held.position.z))
	game.held.snap()


func _wait_for_turn() -> void:
	for i: int in 1800:
		if game.state in [Game.State.PLACING, Game.State.GAME_OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")
