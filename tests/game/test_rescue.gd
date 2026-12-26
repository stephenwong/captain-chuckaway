extends GutTest
## The pull of an implosion, and the rescue match when no group can help a low core.

const CORE := Vector3(1.0, 0.9, 0.0)


func test_a_pull_points_at_the_group_and_fades_with_distance() -> void:
	var near: Vector3 = Pull.at(Vector3.ZERO, _block(Vector3(1, 0, 0)))
	var far: Vector3 = Pull.at(Vector3.ZERO, _block(Vector3(3, 0, 0)))
	assert_almost_eq(near.normalized(), Vector3.RIGHT, Vector3.ONE * 0.01)
	assert_gt(near.length(), far.length())
	assert_gt(far.length(), 0.0)
	assert_eq(Pull.at(Vector3.ZERO, _block(Vector3(9, 0, 0))), Vector3.ZERO)


func test_the_core_resists_being_pulled_up_but_not_down() -> void:
	var above: Array[Vector3] = _block(Vector3(0, 2, 0))
	var below: Array[Vector3] = _block(Vector3(0, -2, 0))
	assert_almost_eq(Pull.on_core(Vector3.ZERO, above).y, Pull.at(Vector3.ZERO, above).y * 0.25, 0.001)
	assert_eq(Pull.on_core(Vector3.ZERO, below), Pull.at(Vector3.ZERO, below))


func test_only_a_group_over_the_hatch_that_pulls_inwards_helps() -> void:
	assert_true(Rescue.helps(CORE, _block(Vector3(0, 0.5, 0))))
	assert_false(Rescue.helps(CORE, _block(Vector3(1.8, 0.9, 0))), "it pulls away from the hatch")
	assert_false(Rescue.helps(CORE, _block(Vector3(-0.2, 3.0, 0))), "it is above the core")
	assert_true(Rescue.helps(Vector3(0.1, 1.2, 0), _block(Vector3(0.2, 0.5, 0))), "a central core needs no sideways pull")


func test_a_rescue_makes_three_touching_pieces_match() -> void:
	var places: Dictionary[int, Vector3] = {
		1: Vector3(0, 0.5, 0), 2: Vector3(-0.8, 0.5, 0), 3: Vector3(0, 0.5, 0.8), 4: Vector3(1.8, 0.9, 1)
	}
	var kinds: Dictionary[int, int] = {1: 0, 2: 1, 3: 2, 4: 0}
	var touching: Array[Vector2i] = [Vector2i(1, 2), Vector2i(1, 3), Vector2i(3, 4)]
	var changes: Dictionary[int, int] = Rescue.pick(CORE, places, kinds, touching)
	for id: int in changes:
		kinds[id] = changes[id]
	var groups: Array[Array] = Groups.tappable(Groups.find(kinds, touching))
	assert_eq(groups.size(), 1)
	var ids: Array = groups[0]
	assert_true(1 in ids and 2 in ids and 3 in ids)


func test_a_match_that_cannot_help_does_not_stop_the_search() -> void:
	var core := Vector3(0.7, 1.1, 0)
	# Pieces 1 to 6 already match, but together they pull the core away from the hatch.
	var places: Dictionary[int, Vector3] = {
		1: Vector3(0, 0.5, 0), 2: Vector3(0.5, 0.5, 0), 3: Vector3(0, 0.5, 0.8),
		4: Vector3(1.5, 0.9, 0), 5: Vector3(1.9, 1.2, 0), 6: Vector3(1.9, 1.2, 1),
		7: Vector3(-0.6, 0.5, 0), 8: Vector3(-0.6, 0.5, -0.7), 9: Vector3(-0.6, 0.5, 0.7)
	}
	var kinds: Dictionary[int, int] = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 1, 8: 2, 9: 3}
	var touching: Array[Vector2i] = [
		Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 4), Vector2i(4, 5), Vector2i(5, 6),
		Vector2i(7, 8), Vector2i(7, 9)
	]
	assert_false(Rescue.pick(core, places, kinds, touching).is_empty())


func test_a_rescue_leaves_heavy_junk_alone_and_can_find_nothing() -> void:
	var places: Dictionary[int, Vector3] = {1: Vector3(0, 0.5, 0), 2: Vector3(-0.8, 0.5, 0), 3: Vector3(0, 0.5, 0.8)}
	var kinds: Dictionary[int, int] = {1: 0, 2: Groups.HEAVY, 3: 2}
	var touching: Array[Vector2i] = [Vector2i(1, 2), Vector2i(1, 3)]
	assert_true(Rescue.pick(CORE, places, kinds, touching).is_empty())
	assert_true(Rescue.pick(CORE, {}, {}, []).is_empty())


func test_only_a_low_core_can_be_rescued() -> void:
	assert_true(Rescue.is_low(CORE))
	assert_false(Rescue.is_low(Vector3(0, 3, 0)))


func test_a_rescue_is_due_after_two_stuck_turns_and_gives_up_after_three_tries() -> void:
	var rescue := Rescue.new()
	var useless: Array = [_block(Vector3(1.8, 0.9, 0))]
	assert_false(rescue.is_due(CORE, useless))
	assert_false(rescue.is_due(CORE, [_block(Vector3(0, 0.5, 0))]), "a group that helps starts the count again")
	assert_false(rescue.is_due(CORE, useless))
	assert_true(rescue.is_due(CORE, useless))
	for number: int in Rescue.MAX_TRIES - 1:
		rescue.made()
		assert_true(rescue.is_due(CORE, useless), "a rescue that made no match is tried again at once")
	rescue.made()
	assert_true(rescue.is_unseen)
	assert_false(rescue.is_due(CORE, useless), "the player has to do something first")
	rescue.tapped()
	assert_eq([rescue.tries, rescue.is_unseen], [0, false])



## Three pieces around a middle.
func _block(middle: Vector3) -> Array[Vector3]:
	return [middle, middle + Vector3(0, 0, 0.4), middle - Vector3(0, 0, 0.4)]
