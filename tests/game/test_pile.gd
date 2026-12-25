extends GutTest
## Physics checks on the hold, the hatch and the pile, without any turns.

var pile: Pile
var ball: JunkType = load("res://game/junk/ball.tres")
var crate: JunkType = load("res://game/junk/crate.tres")


func before_each() -> void:
	pile = Pile.new()
	add_child_autofree(Hold.new())
	add_child_autofree(pile)
	pile.core.freeze = true
	pile.core.position = Vector3(0, 15, 0)


func test_a_full_pile_settles_inside_the_walls() -> void:
	pile.core.freeze = false
	pile.fill(7)
	assert_eq(pile.pieces().size(), 92)
	await wait_physics_frames(120)
	await wait_until(pile.is_still, 8.0)
	assert_true(pile.is_still())
	assert_eq(pile.pieces().size(), 92)
	for body: JunkBody in pile.pieces():
		assert_between(body.position.x, -Hold.HALF_WIDTH, Hold.HALF_WIDTH)
		assert_between(body.position.z, -Hold.HALF_WIDTH, Hold.HALF_WIDTH)
		assert_between(body.position.y, 0.0, Hold.RIM + 1.0)
	assert_gt(pile.core.position.y, 1.0, "the core must start buried, not at the hatch")


func test_the_same_seed_gives_the_same_start() -> void:
	pile.fill(42)
	var other := Pile.new()
	add_child_autofree(other)
	other.fill(42)
	for i: int in pile.pieces().size():
		assert_eq(other.pieces()[i].type, pile.pieces()[i].type)
		assert_eq(other.pieces()[i].transform, pile.pieces()[i].transform)


func test_a_treasure_swaps_one_piece_and_leaves_the_rest_alone() -> void:
	pile.fill(42, true)
	var other := Pile.new()
	add_child_autofree(other)
	other.fill(42)
	assert_eq(pile.pieces().size(), other.pieces().size() - 1)
	for body: JunkBody in pile.pieces():
		var same: JunkBody = other.pick([body.id])[0]
		assert_eq([body.type, body.transform], [same.type, same.transform])
	var again := Pile.new()
	add_child_autofree(again)
	again.fill(42, true)
	assert_eq(again.treasure.position, pile.treasure.position)
	assert_eq(again.beam.position, pile.beam.position)
	assert_lt(pile.treasure.position.x * pile.beam.position.x, 0.0, "it starts opposite its beam")


func test_the_treasure_settles_inside_and_away_from_the_core() -> void:
	pile.core.freeze = false
	for number: int in 3:
		var fresh := Pile.new()
		add_child(fresh)
		fresh.fill(100 + number, true)
		assert_gt(fresh.treasure.position.distance_to(fresh.core.position), 1.2)
		await wait_physics_frames(120)
		await wait_until(fresh.is_still, 8.0)
		var at: Vector3 = fresh.treasure.position
		assert_between(at.y, 0.3, Hold.RIM)
		assert_lt(maxf(absf(at.x), absf(at.z)), Hold.HALF_WIDTH)
		fresh.free()


func test_only_the_core_passes_the_hatch() -> void:
	for type: JunkType in JunkType.load_all():
		var body: JunkBody = pile.add(type, Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0)))
		await wait_physics_frames(90)
		assert_gt(body.position.y, 0.0, type.name + " must rest on the grate")
		body.free()
	pile.core.position = Vector3(1.2, 2.0, 0.4)
	pile.core.freeze = false
	await wait_physics_frames(180)
	assert_true(pile.core.is_out(), "the slope must roll the core to the hatch")


func test_touching_pieces_are_reported_and_distant_ones_are_not() -> void:
	var first: JunkBody = pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)))
	var near: JunkBody = pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(0.82, 3, 0)))
	var far: JunkBody = pile.add(ball, Transform3D(Basis.IDENTITY, Vector3(-1.1, 3, 0)))
	for body: JunkBody in [first, near, far]:
		body.freeze = true
	await wait_physics_frames(2)
	var pairs: Array[Vector2i] = pile.touching()
	assert_has(pairs, Vector2i(first.id, near.id))
	assert_eq(pairs.filter(func(pair: Vector2i) -> bool: return far.id in [pair.x, pair.y]), [] as Array[Vector2i])


func test_converting_changes_the_kind_and_keeps_the_place() -> void:
	var old: JunkBody = pile.add(crate, Transform3D(Basis.IDENTITY, Vector3(1, 3, 1)))
	var target: JunkBody = pile.add(ball, Transform3D(Basis.IDENTITY, Vector3(-1, 3, 1)))
	pile.convert_pieces({old.id: pile.kinds()[target.id]} as Dictionary[int, int])
	assert_eq(pile.pieces().size(), 2)
	var swapped: JunkBody = pile.pieces()[1]
	assert_eq(swapped.type, ball)
	assert_eq(swapped.position, Vector3(1, 3, 1))
	await wait_physics_frames(1)
