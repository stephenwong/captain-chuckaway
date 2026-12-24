extends GutTest
## Matching groups, chains and the last-resort match, with no physics.

const H: int = Groups.HEAVY


func test_three_touching_matches_can_be_tapped() -> void:
	var clusters: Array[Array] = Groups.find({1: 0, 2: 0, 3: 0, 4: 0}, _pairs([[1, 2], [2, 3]]))
	assert_eq(_sorted(clusters), [[1, 2, 3], [4]])
	assert_eq(_sorted(Groups.tappable(clusters)), [[1, 2, 3]])


func test_two_matches_are_too_few() -> void:
	var clusters: Array[Array] = Groups.find({1: 0, 2: 0}, _pairs([[1, 2]]))
	assert_eq(Groups.tappable(clusters).size(), 0)
	assert_eq(Groups.missing(clusters[0]), 1)
	assert_eq(Groups.missing([1]), 2)
	assert_eq(Groups.missing([1, 2, 3, 4]), 0)


func test_other_kinds_do_not_join_or_link_a_group() -> void:
	var clusters: Array[Array] = Groups.find({1: 0, 2: 0, 3: 1, 4: 0}, _pairs([[1, 2], [2, 3], [3, 4]]))
	assert_eq(_sorted(clusters), [[1, 2], [3], [4]])


func test_repeated_and_unknown_pairs_are_harmless() -> void:
	var clusters: Array[Array] = Groups.find({1: 0, 2: 0}, _pairs([[1, 2], [2, 1], [1, 1], [2, 99]]))
	assert_eq(_sorted(clusters), [[1, 2]])


func test_an_empty_pile_has_no_groups() -> void:
	assert_eq(Groups.find({}, []).size(), 0)


func test_heavy_junk_never_groups_or_links_a_group() -> void:
	var clusters: Array[Array] = Groups.find({1: H, 2: H, 3: H, 4: 0, 5: 0}, _pairs([[1, 2], [2, 3], [3, 4], [3, 5]]))
	assert_eq(_sorted(clusters), [[4], [5]])


func test_only_new_matches_of_four_go_off_by_themselves() -> void:
	var groups: Array[Array] = [[1, 2, 3], [4, 5, 6, 7], [8, 9, 10, 11]]
	assert_eq(Groups.chaining(groups, [8]), [[4, 5, 6, 7]] as Array[Array], "three is too few, and 8 was waiting")
	assert_eq(Groups.chaining(groups, []).size(), 2)


func test_last_resort_copies_the_nearest_kind_and_skips_heavy_junk() -> void:
	var kinds: Dictionary[int, int] = {1: H, 2: 3, 3: 0, 4: H, 5: 1, 6: 3, 7: 2, 8: 4}
	var changes: Dictionary[int, int] = Groups.last_resort(kinds, [1, 2, 3, 4, 5, 6, 7, 8])
	assert_eq(changes, {3: 3, 5: 3, 7: 3} as Dictionary[int, int])


func test_last_resort_needs_three_ordinary_pieces() -> void:
	assert_eq(Groups.last_resort({1: 0, 2: 1, 3: H}, [1, 2, 3]).size(), 0)


func _pairs(list: Array) -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	for pair: Array in list:
		pairs.append(Vector2i(pair[0], pair[1]))
	return pairs


func _sorted(groups: Array[Array]) -> Array:
	var copy: Array = groups.duplicate(true)
	for group: Array in copy:
		group.sort()
	copy.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return copy
