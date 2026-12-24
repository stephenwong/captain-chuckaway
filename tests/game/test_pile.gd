extends GutTest
## Physics scenes. These check for acceptable outcomes, never exact positions.

var game: Game


func before_each() -> void:
	Game.crushing_on = true
	game = load("res://game/game.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(2)


func after_all() -> void:
	Game.crushing_on = true


func test_full_layer_is_crushed_and_the_fall_sets_off_a_chain() -> void:
	# Slabs and the crates' lower halves fill layer 0, but only the slabs are centred in it.
	# The crates then fall and fill layer 0 again.
	_add_slabs()
	_add_crates(0.5, 7)
	game.start_settling()
	await _wait_for_turn()
	assert_eq(game.pile.bodies().size(), 0)
	assert_eq(game.score.scrap, 6 * 40 + 7 * 20 * 2)
	assert_eq(game.score.best_chain, 2)
	assert_eq(game.score.chain, 0, "the chain must end with the turn")


func test_part_filled_layer_is_crushed_only_as_part_of_a_chain() -> void:
	# Five crates fill about 45% of the layer they stand in.
	_add_crates(0.0, 5)
	game.start_settling()
	await _wait_for_turn()
	assert_between(game.fills[0], TurnRules.CHAIN_POINT, TurnRules.CRUSH_POINT)
	assert_eq(game.pile.bodies().size(), 5, "45% must not start a chain")
	game.pile.crush(game.pile.bodies())
	_add_slabs()
	_add_crates(0.5, 5)
	game.start_settling()
	await _wait_for_turn()
	assert_eq(game.pile.bodies().size(), 0, "45% must carry a chain on")
	assert_eq(game.score.scrap, 6 * 40 + 5 * 20 * 2)


func test_three_nearly_full_layers_chain_without_a_full_one() -> void:
	# Every crate stands inside one layer, and each layer is about 47% full.
	var crate: JunkType = _type("Cargo crate").duplicate(true)
	(crate.parts[0].mesh as BoxMesh).size = Vector3(1.2, 1.0, 1.2)
	for layer: int in 3:
		for i: int in 5:
			@warning_ignore("integer_division")
			var at := Vector3((i % 3 - 1) * 1.3, layer + 0.5, (i / 3 - 1) * 1.3)
			game.pile.add(crate, Transform3D(Basis.IDENTITY, at))
	game.start_settling()
	await _wait_for_turn()
	assert_eq(game.score.best_chain, 2)
	assert_eq(game.pile.bodies().size(), 0)


func test_gauges_show_the_lower_target_during_a_chain_only() -> void:
	var targets: Array[float] = []
	game.crush_started.connect(func(_layers: Array[int]) -> void: targets.append(game.hud.target))
	_add_slabs()
	_add_crates(0.5, 5)
	game.start_settling()
	await _wait_for_turn()
	assert_eq(targets, [TurnRules.CRUSH_POINT, TurnRules.CHAIN_POINT] as Array[float])
	assert_eq(game.hud.target, TurnRules.CRUSH_POINT, "the next drop starts from the normal target")


func test_crushing_off_keeps_the_pile_and_the_gauges() -> void:
	Game.crushing_on = false
	_add_crates(0.0, 9)
	game.start_settling()
	await _wait_for_turn()
	assert_eq(game.pile.bodies().size(), 9)
	assert_eq(game.score.scrap, 0)
	assert_gt(game.fills[0], TurnRules.CRUSH_POINT)


func test_sleeping_junk_falls_when_its_support_is_crushed() -> void:
	var lower: JunkBody = _add("Cargo crate", Vector3(0, 0.6, 0))
	var upper: JunkBody = _add("Cargo crate", Vector3(0, 1.8, 0))
	for i: int in 600:
		if upper.sleeping and lower.sleeping:
			break
		await wait_physics_frames(1)
	assert_true(upper.sleeping, "the pile must be asleep or this proves nothing")
	game.pile.crush([lower])
	await wait_seconds(1.5)
	assert_almost_eq(upper.global_position.y, 0.6, 0.05)


func test_wedge_on_its_slope_is_inside_the_hold() -> void:
	# The middle of its bounding box lies on the slope, so it touches the floor.
	var wedge: JunkBody = _add("Computer terminal", Vector3(0, 0.01, 0))
	wedge.basis = Basis(Vector3.BACK, deg_to_rad(-135))
	await wait_seconds(1.0)
	assert_lt(wedge.global_position.y, 0.01, "this must reproduce the slope lying on the floor")
	assert_false(wedge.has_escaped())
	assert_almost_eq(game.pile.heights()[0], 0.28, 0.03)


func test_overflow_ends_the_run() -> void:
	for i: int in 6:
		_add("Cargo crate", Vector3(0, 0.6 + i * 1.2, 0))
	game.start_settling()
	await _wait_for_turn()
	assert_eq(game.state, Game.State.GAME_OVER)
	game.hud.drop_pressed.emit()
	assert_eq(game.pile.bodies().size(), 6, "nothing can be dropped after the run ends")


func test_full_hold_settles_inside_the_walls_and_the_gauges_are_accurate() -> void:
	Game.crushing_on = false
	var types: Array[JunkType] = JunkType.load_all()
	var worst: float = 0.0
	for i: int in 70:
		if game.state == Game.State.GAME_OVER:
			break
		game.held.show_type(types[i % types.size()])
		for turns: int in randi_range(0, 3):
			game.hud.tip_pressed.emit()
		# Every third piece is pushed into a corner, where toppling out is likeliest.
		var reach: float = 9.0 if i % 3 == 0 else 1.5
		game.held.slide(Vector2(randf_range(-reach, reach), randf_range(-reach, reach)))
		game.hud.drop_pressed.emit()
		await _wait_for_turn()
		if i % 10 == 9:
			worst = maxf(worst, _gauge_error())
	assert_eq(game.state, Game.State.GAME_OVER, "the hold never filled")
	assert_gt(game.pile.bodies().size(), 12, "random piles vary, but this few means it ended early")
	await wait_seconds(5.0)
	worst = maxf(worst, _gauge_error())
	var still: bool = game.pile.is_still()
	assert_true(still, "a full hold must settle")
	for body: JunkBody in game.pile.bodies():
		assert_false(body.has_escaped(), str(body.global_position))
	assert_lt(worst, 0.05, "gauge error")
	gut.p("pieces %d, fills %s, worst gauge error %.3f, last fill check %.1f ms" % [
		game.pile.bodies().size(), game.fills, worst, game.fill_ms
	])


func _gauge_error() -> float:
	var solids: Array[Fill.Solid] = game.pile.solids()
	var coarse: Array[float] = Fill.measure(solids)
	var dense: Array[float] = Fill.measure(solids, 48, 12)
	var worst: float = 0.0
	for layer: int in coarse.size():
		worst = maxf(worst, absf(coarse[layer] - dense[layer]))
	return worst


func _wait_for_turn() -> void:
	for i: int in 1800:
		if game.state in [Game.State.PLACING, Game.State.GAME_OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func _add_slabs() -> void:
	for x: float in [-0.9, 0.9]:
		for z: float in [-1.3, 0.0, 1.3]:
			_add("Battery pack", Vector3(x, 0.25, z))


func _add_crates(bottom: float, count: int) -> void:
	for i: int in count:
		@warning_ignore("integer_division")
		_add("Cargo crate", Vector3((i % 3 - 1) * 1.3, bottom + 0.6, (i / 3 - 1) * 1.3))


func _add(type_name: String, at: Vector3) -> JunkBody:
	return game.pile.add(_type(type_name), Transform3D(Basis.IDENTITY, at))


func _type(type_name: String) -> JunkType:
	for type: JunkType in JunkType.load_all():
		if type.name == type_name:
			return type
	return null
