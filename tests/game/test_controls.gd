extends GutTest
## Drives the real scene with touches and button presses.

var game: Game


func before_each() -> void:
	Game.crushing_on = false
	game = load("res://game/game.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(2)


func after_all() -> void:
	Game.crushing_on = true


func test_dragging_on_the_hold_moves_the_piece_and_lifting_never_drops() -> void:
	var start: Vector3 = game.held.position
	var from: Vector2 = game.camera.unproject_position(start)
	_touch(from, true)
	_drag(from, Vector2(120, 0))
	assert_gt(game.held.position.x, start.x + 0.1)
	assert_almost_eq(game.held.position.z, start.z, 0.01)
	_touch(from + Vector2(120, 0), false)
	await wait_seconds(1.2)
	assert_eq(_dropped().size(), 0)
	assert_true(game.held.visible)


func test_dragged_piece_stays_inside_the_hold() -> void:
	var from: Vector2 = game.camera.unproject_position(game.held.position)
	_touch(from, true)
	_drag(from, Vector2(5000, 5000))
	var half: Vector3 = game.held.type.half_size(game.held.turn)
	assert_lte(game.held.position.x + half.x, Hold.HALF_WIDTH)
	assert_lte(game.held.position.z + half.z, Hold.HALF_WIDTH)


func test_turning_at_the_edge_keeps_the_piece_inside() -> void:
	for type: JunkType in JunkType.load_all():
		game.held.show_type(type)
		for turns: int in 8:
			game.held.slide(Vector2(99, 99))
			if turns % 2 == 0:
				game.hud.spin_pressed.emit()
			else:
				game.hud.tip_pressed.emit()
			var half: Vector3 = type.half_size(game.held.turn)
			assert_lte(game.held.position.x + half.x, Hold.HALF_WIDTH)
			assert_lte(game.held.position.z + half.z, Hold.HALF_WIDTH)
			assert_gt(game.held.position.y - half.y, Hold.HEIGHT)


func test_second_finger_is_ignored() -> void:
	var from: Vector2 = game.camera.unproject_position(game.held.position)
	_touch(from, true)
	var before: Vector3 = game.held.position
	_touch(from, true, 1)
	_drag(from, Vector2(100, 0), 1)
	assert_eq(game.held.position, before)


func test_swipe_outside_the_hold_changes_view_once_and_leaves_the_piece() -> void:
	var before: Vector3 = game.held.position
	var from := Vector2(20, 900)
	assert_false(game.camera.is_over_hold(from))
	_touch(from, true)
	_drag(from, Vector2(100, 0))
	_drag(from + Vector2(100, 0), Vector2(100, 0))
	_touch(from + Vector2(200, 0), false)
	assert_eq(game.camera.view, 3)
	assert_eq(game.held.position, before)


func test_drag_right_follows_the_finger_in_every_view() -> void:
	for view: int in 4:
		game.held.position = Vector3(0, game.held.position.y, 0)
		await wait_seconds(ViewCamera.SWING_TIME + 0.1)
		assert_eq(game.camera.view, view)
		var from: Vector2 = game.camera.unproject_position(game.held.position)
		_touch(from, true)
		_drag(from, Vector2(60, 0))
		_touch(from, false)
		var after: Vector2 = game.camera.unproject_position(game.held.position)
		assert_almost_eq(after, from + Vector2(60, 0), Vector2.ONE * 2.0)
		game.camera.swing(1)


func test_only_drop_releases_and_the_preview_comes_next() -> void:
	var held_type: JunkType = game.held.type
	var preview: JunkType = game.bag.peek()
	game.hud.drop_pressed.emit()
	game.hud.drop_pressed.emit()
	await _wait_for_turn()
	assert_eq(_dropped().size(), 1, "a double press must not drop twice")
	assert_eq(_dropped()[0].type, held_type)
	assert_eq(game.held.type, preview)
	assert_true(game.held.visible)


func test_piece_lands_where_the_outline_shows() -> void:
	# A flat crate on the empty floor cannot topple, so it must stop on the outline.
	for type: JunkType in JunkType.load_all():
		if type.name == "Cargo crate":
			game.held.show_type(type)
	await wait_physics_frames(2)
	var outline: Vector3 = game.held.outline.global_position
	assert_almost_eq(outline.y, 0.6, 0.02)
	game.hud.drop_pressed.emit()
	await wait_seconds(2.5)
	assert_almost_eq(_dropped()[0].global_position, outline, Vector3.ONE * 0.05)


func test_only_camera_facing_walls_are_hidden() -> void:
	await wait_process_frames(2)
	assert_eq(_hidden_walls(), 1)
	game.camera.toggle_top()
	await wait_seconds(ViewCamera.SWING_TIME + 0.1)
	assert_eq(_hidden_walls(), 0)


func test_twenty_pieces_against_the_walls_stay_in_the_hold() -> void:
	for i: int in 20:
		if game.state == Game.State.GAME_OVER:
			break
		game.held.slide(Vector2(99 if i % 2 else -99, 99 if i % 4 < 2 else -99))
		game.hud.tip_pressed.emit()
		game.hud.drop_pressed.emit()
		await _wait_for_turn()
	for body: RigidBody3D in _dropped():
		var at: Vector3 = body.global_position
		assert_true(absf(at.x) < Hold.HALF_WIDTH and absf(at.z) < Hold.HALF_WIDTH and at.y > 0.0, str(at))


func _wait_for_turn() -> void:
	for i: int in 1800:
		if game.state in [Game.State.PLACING, Game.State.GAME_OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func _dropped() -> Array:
	return game.pile.get_children()


func _hidden_walls() -> int:
	return game.hold.walls.filter(func(wall: Node3D) -> bool: return not wall.visible).size()


func _touch(at: Vector2, pressed: bool, finger: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _drag(from: Vector2, by: Vector2, finger: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = from + by
	event.relative = by
	get_viewport().push_input(event, true)
