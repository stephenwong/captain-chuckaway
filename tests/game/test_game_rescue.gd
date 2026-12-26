extends PlayTest
## The help a stuck player gets: rescues, shakes and the last resort.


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
	assert_eq((game.get_node("%BannerTitle") as Label).text, "Need a hand?")
	assert_string_contains((game.get_node("%BannerReason") as Label).text, "Tap the flashing")
	assert_true(game.groups.any(func(group: Array) -> bool:
		return Rescue.helps(game.pile.core.position, game.pile.places(group))))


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
	assert_eq(game._rescue.tries, Rescue.MAX_TRIES)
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
	game._rescue.is_unseen = true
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
	game._finger.press(others[0])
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


## Adds a piece that stays put even when the test moves new pieces away.
func _add_still(type: JunkType, at: Vector3) -> void:
	var body: JunkBody = game.pile.add(type, Transform3D.IDENTITY)
	body.freeze = true
	body.position = at


func _count_kind(type: JunkType) -> int:
	return game.pile.pieces().filter(func(body: JunkBody) -> bool: return body.type == type).size()
