extends GutTest
## Supply rules: five of eight types per run, no early repeats, honest preview.

const ALL: Array = ["a", "b", "c", "d", "e", "f", "g", "h"]


func test_run_uses_five_types_and_each_appears_once_before_any_repeats() -> void:
	for run: int in 50:
		var bag := JunkBag.new(ALL)
		var seen: Dictionary = {}
		for round_number: int in 4:
			var this_round: Dictionary = {}
			for i: int in JunkBag.TYPES_PER_RUN:
				var piece: Variant = bag.draw()
				this_round[piece] = true
				seen[piece] = true
			assert_eq(this_round.size(), 5, "a type repeated within a round")
		assert_eq(seen.size(), 5, "types changed during the run")


func test_different_runs_use_different_types() -> void:
	var seen: Dictionary = {}
	for run: int in 100:
		seen[JunkBag.new(ALL).draw()] = true
	assert_eq(seen.size(), ALL.size())


func test_preview_matches_the_next_piece() -> void:
	var bag := JunkBag.new(ALL)
	for i: int in 30:
		var preview: Variant = bag.peek()
		assert_eq(bag.draw(), preview)


func test_does_not_change_the_callers_list() -> void:
	var types: Array = ALL.duplicate()
	JunkBag.new(types)
	assert_eq(types, ALL)
