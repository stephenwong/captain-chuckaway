extends GutTest
## Tip prediction: plain geometry first, then the outline colour in the real scene.

var game: Game


func before_each() -> void:
	Game.crushing_on = false
	game = load("res://game/game.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(2)


func after_all() -> void:
	Game.crushing_on = true


func test_margin_is_the_distance_to_the_edge_of_support() -> void:
	var square: PackedVector2Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	assert_almost_eq(Balance.margin(square, Vector2.ZERO), 1.0, 0.001)
	assert_almost_eq(Balance.margin(square, Vector2(0.8, 0)), 0.2, 0.001)
	assert_almost_eq(Balance.margin(square, Vector2(1.5, 0)), -0.5, 0.001)
	assert_false(Balance.is_off_balance(square, Vector2(0.8, 0)))
	assert_true(Balance.is_off_balance(square, Vector2(0.99, 0)))


func test_a_point_or_a_line_cannot_hold_a_piece() -> void:
	assert_true(Balance.is_off_balance([], Vector2.ZERO))
	assert_true(Balance.is_off_balance([Vector2.ZERO], Vector2.ZERO))
	assert_true(Balance.is_off_balance([Vector2.LEFT, Vector2.RIGHT], Vector2.ZERO))


func test_pivot_is_the_closest_edge_of_support() -> void:
	var square: PackedVector2Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	assert_almost_eq(Balance.pivot(square, Vector2(2, 0.5)), Vector2(1, 0.5), Vector2.ONE * 0.001)


func test_centre_of_mass_matches_the_physics_engine() -> void:
	for type: JunkType in JunkType.load_all():
		var body: JunkBody = game.pile.add(type, Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)))
		await wait_physics_frames(1)
		assert_almost_eq(type.centre(), body.centre() - body.global_position, Vector3.ONE * 0.01, type.name)
		body.free()


func test_no_warning_on_the_flat_floor() -> void:
	for type: JunkType in JunkType.load_all():
		game.held.show_type(type)
		await wait_physics_frames(1)
		assert_false(game.held.will_tip, type.name)


func test_warns_when_hanging_over_an_edge_and_clears_when_moved() -> void:
	var crate: JunkType = load("res://game/junk/cargo_crate.tres")
	game.pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(0, 0.59, 0)))
	await wait_physics_frames(30)
	game.held.show_type(load("res://game/junk/hull_girder.tres"))
	await wait_physics_frames(2)
	assert_false(game.held.will_tip, "centred on the crate")
	game.held.slide(Vector2(0.69, 0))
	await wait_physics_frames(2)
	assert_true(game.held.will_tip, "its centre is past the crate's edge")
	game.held.slide(Vector2(-0.69, 0))
	await wait_physics_frames(2)
	assert_false(game.held.will_tip)


func test_no_warning_when_a_neighbour_props_the_piece_up() -> void:
	# The girder hangs off the lower crate, but there is another crate just under its far end.
	var crate: JunkType = load("res://game/junk/cargo_crate.tres")
	var slab: JunkType = load("res://game/junk/battery_pack.tres")
	game.pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(-1.3, 0.6, 0)))
	game.pile.add(slab, Transform3D(Basis.IDENTITY, Vector3(1.1, 0.25, 0)))
	game.pile.add(slab, Transform3D(Basis.IDENTITY, Vector3(1.1, 0.75, 0)))
	await wait_physics_frames(60)
	game.held.show_type(load("res://game/junk/hull_girder.tres"))
	await wait_physics_frames(2)
	assert_almost_eq(game.held.outline.global_position.y, 1.5, 0.05, "it must rest on the crate")
	assert_false(game.held.will_tip)
