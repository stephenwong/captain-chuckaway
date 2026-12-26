extends GutTest
## Checks that the effects and the camera look after themselves and never get in the way of play.

var game: Game


func before_all() -> void:
	Settings.path = "user://test-settings.cfg"


func before_each() -> void:
	Settings.shake_on = true
	Settings.vibration_on = false
	Game.pile_seed = 1101
	Game.with_treasure = false
	game = (load("res://game/play/game.tscn") as PackedScene).instantiate()
	add_child_autofree(game)


func after_all() -> void:
	Settings.vibration_on = true
	Game.pile_seed = 0
	Game.with_treasure = true


func test_the_opening_swoop_moves_the_view_and_ends_where_it_should() -> void:
	var home: Transform3D = game.camera.transform
	await wait_process_frames(3)
	assert_gt(game.camera.position.distance_to(home.origin), 1.0)
	await wait_seconds(ViewCamera._ARRIVE_TIME + 0.05)
	assert_almost_eq(game.camera.position, home.origin, Vector3.ONE * 0.01)
	assert_eq(game.state, Game.State.FILLING, "it is over before the pile can be tapped")


func test_the_view_glides_on_after_a_drag_until_a_finger_stops_it() -> void:
	await wait_seconds(ViewCamera._ARRIVE_TIME + 0.05)
	_touch(true)
	for step: int in 6:
		var event := InputEventScreenDrag.new()
		event.relative = Vector2(40, 0)
		game.camera._unhandled_input(event)
		await wait_process_frames(1)
	_touch(false)
	var let_go: float = game.camera._yaw
	await wait_process_frames(5)
	assert_lt(game.camera._yaw, let_go)
	_touch(true)
	var stopped: float = game.camera._yaw
	await wait_process_frames(5)
	assert_eq(game.camera._yaw, stopped)


func test_many_blasts_at_once_are_capped_and_all_go_away() -> void:
	var before: int = game.effects.get_child_count()
	for number: int in 20:
		game.effects.blast(Vector3.UP, Color.RED, 12)
	assert_lte(game.effects.get_child_count(), before + Effects._MOST_BLASTS)
	await wait_seconds(1.6)
	assert_eq(game.effects.get_child_count(), before)


func test_effects_go_on_being_made_ready_until_the_curtain_opens() -> void:
	Curtain._running = Curtain.new()
	await wait_process_frames(FxWarmUp._FRAMES + 3)
	assert_eq(game.camera.find_children("*", "FxWarmUp", false, false).size(), 1)
	Curtain._running.free()
	await wait_process_frames(FxWarmUp._FRAMES + 3)
	assert_eq(game.camera.find_children("*", "FxWarmUp", false, false).size(), 0)


func test_the_whole_pile_drains_away_at_the_end() -> void:
	for body: JunkBody in game.pile.pieces():
		body.linear_velocity = Vector3.ZERO
	var finale: Finale = game.get_node("%Finale")
	finale.play()
	assert_eq(game.pile.pieces().size(), 0, "none of it counts as junk any more")
	await wait_for_signal(finale.finished, 5.0)
	assert_eq(finale._drips.size(), 0)
	assert_eq(game.pile.find_children("*", "JunkBody", false, false).size(), 0)


func test_every_kind_of_junk_throws_something_of_its_own() -> void:
	for type: JunkType in JunkType.load_all():
		assert_has(FxKinds.ALL, type.name.to_lower())
		assert_false(FxKinds.extras(type.name.to_lower()).is_empty())


func _touch(is_down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = is_down
	event.position = Vector2(5, 900)
	game.camera._unhandled_input(event)
