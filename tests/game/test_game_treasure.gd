extends PlayTest
## The core and the golden toilet getting out, in every order.


func test_a_core_rolling_out_between_taps_hides_the_arrow_and_offers_to_stay() -> void:
	await _start_with_treasure()
	for group: Array in game.groups:
		game._finger.press(group)
		if game._finger._arrow.visible:
			break
	assert_true(game._finger._arrow.visible)
	_drop_core()
	await wait_physics_frames(3)
	assert_eq(game.state, Game.State.SETTLING)
	assert_false(game._finger._arrow.visible)
	assert_false(game._finger._treasure_arrow.visible)
	assert_false(_is_shown("%Leave"), "only once the pile has settled")
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_true(_is_shown("%Leave"))
	assert_eq((game.get_node("%BannerReason") as Label).text, "Keep tapping, or leave now")


func test_leaving_wins_at_the_hatch_without_the_treasure() -> void:
	await _start_with_treasure()
	_drop_core()
	await wait_physics_frames(3)
	await _wait_for_turn()
	press(game, "%Leave")
	assert_eq(game.state, Game.State.OVER)
	await wait_seconds(0.6)
	var blast: Node3D = game.effects.get_child(-1)
	assert_almost_eq(blast.global_position, Finale._HATCH, Vector3.ONE * 0.01)
	await wait_for_signal(game.get_node("%Finale").finished, 5.0)
	assert_almost_eq(game.pile.treasure.position.y, Finale._LEFT_BEHIND.y, 0.05, "it drops to the floor")
	assert_true(game.run.won)
	assert_false(game.run.treasure_saved)


func test_turns_still_settle_early_after_the_core_has_left() -> void:
	await _start_with_treasure()
	_drop_core()
	await wait_physics_frames(3)
	await _wait_for_turn()
	# A quick turn can be ready just before the core has dropped clear of the floor.
	await wait_physics_frames(30)
	assert_true(game.pile.core.freeze, "parked below the floor")
	assert_false(game.pile.core.visible)
	assert_gt(game.pile.core.position.y, -3.0, "it must not fall for ever")
	assert_true(game.pile.core.is_still(), "it no longer holds up a turn")
	assert_does_not_have(game.pile.balls(), game.pile.core)
	assert_eq(game.left, ["core"] as Array[String], "counted once")


func test_the_beam_saves_the_toilet_and_play_goes_on_for_the_core() -> void:
	await _start_with_treasure()
	game.pile.treasure.position = game.pile.beam.position * Vector3(0.7, 1, 1)
	await wait_physics_frames(3)
	assert_true(game.run.treasure_saved)
	assert_false(game.run.won)
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_false(_is_shown("%Leave"), "the core is still inside")
	await wait_seconds(0.8)
	assert_false(game.pile.treasure.visible)
	assert_eq(game.left, ["treasure"] as Array[String])


func test_the_core_hatch_flushes_the_toilet_and_the_core_can_still_win() -> void:
	await _start_with_treasure()
	for body: JunkBody in game.pile.pieces().slice(12):
		body.free()
	game.pile.treasure.position = Vector3(0, -0.2, 0)
	await wait_physics_frames(3)
	assert_false(game.run.treasure_saved)
	assert_eq((game.get_node("%BannerTitle") as Label).text, "Toilet flushed!")
	_drop_core()
	await _wait_for_turn()
	assert_eq(game.left, ["flushed", "core"] as Array[String])
	assert_true(game.run.won)
	assert_eq(game.state, Game.State.OVER, "there is nothing to stay for")
	assert_false(game.run.treasure_saved)


func test_the_toilet_is_pulled_sideways_twice_as_hard_and_its_arrow_agrees() -> void:
	await _start_with_treasure()
	var toilet: Treasure = game.pile.treasure
	var shown: int = 0
	for group: Array in game.groups:
		var places: Array[Vector3] = game.pile.places(group)
		var usual: Vector3 = Pull.on_core(toilet.position, places)
		var pull: Vector3 = toilet.pull_from(places)
		assert_almost_eq(pull, usual * Vector3(2, 1, 2), Vector3.ONE * 0.001)
		game._finger.press(group)
		if game._finger._treasure_arrow.visible:
			shown += 1
			assert_almost_eq(game._finger._treasure_arrow.basis.y.normalized(), pull.normalized(), Vector3.ONE * 0.01)
	assert_gt(shown, 0)


func test_the_pod_starts_in_view_and_in_front_on_either_side() -> void:
	var sides: Array[float] = []
	for number: int in 8:
		game.free()
		Game.pile_seed = SEED + number
		Game.with_treasure = true
		_start_game()
		var pod: Vector3 = game.pile.beam.pod_place()
		sides.append(signf(pod.x))
		var at: Vector2 = game.camera.unproject_position(pod)
		assert_between(at.x, 0.0, get_viewport().get_visible_rect().size.x)
		assert_lt(pod.distance_to(game.camera.position), Vector3(0, pod.y, 0).distance_to(game.camera.position))
	assert_has(sides, -1.0)
	assert_has(sides, 1.0)


func test_the_pod_leaves_once_the_toilet_is_gone() -> void:
	await _start_with_treasure()
	var beam: RescueBeam = game.pile.beam
	assert_true(beam.visible)
	game.pile.treasure.position = Vector3(0, -0.2, 0)
	await wait_physics_frames(3)
	# The light goes out with the next drawn frame, which can lag behind on a busy PC.
	await wait_process_frames(3)
	assert_false(beam._light.visible, "a flushed toilet cannot be beamed up")
	await wait_seconds(1.2)
	assert_false(beam.visible)


func test_the_core_cannot_use_the_beam() -> void:
	await _start_with_treasure()
	game.pile.core.position = game.pile.beam.position * Vector3(0.7, 1, 1)
	await wait_physics_frames(3)
	assert_eq(game.left, [] as Array[String])


func test_random_play_with_a_treasure_always_finishes() -> void:
	for number: int in 4:
		game.free()
		Game.pile_seed = SEED + number
		Game.with_treasure = true
		_start_game()
		seed(number)
		await _play_until_over()
		assert_eq(game.state, Game.State.OVER)


func _start_with_treasure() -> void:
	game.free()
	Game.with_treasure = true
	_start_game()
	await _wait_for_turn()


func _is_shown(path: String) -> bool:
	return (game.get_node(path) as Control).visible
