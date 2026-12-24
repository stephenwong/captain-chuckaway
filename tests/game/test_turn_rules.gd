extends GutTest
## Crushing, chains, scrap, settling and overflow, with no physics.


func test_layer_is_full_at_exactly_the_crush_point() -> void:
	assert_eq(TurnRules.full_layers([0.5, 0.499, 0.9, 0.0, 0.0, 0.0], 0), [0, 2] as Array[int])


func test_layers_need_less_filling_once_a_chain_has_started() -> void:
	var fills: Array[float] = [0.4, 0.399, 0.5, 0.0, 0.0, 0.0]
	assert_eq(TurnRules.full_layers(fills, 0), [2] as Array[int])
	assert_eq(TurnRules.full_layers(fills, 1), [0, 2] as Array[int])
	assert_eq(TurnRules.full_layers(fills, 4), [0, 2] as Array[int])


func test_three_nearly_full_layers_set_off_the_fullest_one() -> void:
	assert_eq(TurnRules.full_layers([0.45, 0.42, 0.399, 0.0, 0.0, 0.0], 0), [] as Array[int])
	assert_eq(TurnRules.full_layers([0.45, 0.1, 0.47, 0.0, 0.4, 0.0], 0), [2] as Array[int])
	assert_eq(TurnRules.full_layers([0.42, 0.42, 0.42, 0.0, 0.0, 0.0], 0), [0] as Array[int], "lowest wins a tie")
	assert_eq(TurnRules.full_layers([0.45, 0.45, 0.5, 0.0, 0.0, 0.0], 0), [2] as Array[int], "a full layer comes first")


func test_objects_belong_to_the_layer_holding_their_centre() -> void:
	var heights: Array[float] = [0.2, 0.99, 1.0, 2.5, 6.4]
	assert_eq(TurnRules.in_layers(heights, [0]), [0, 1] as Array[int])
	assert_eq(TurnRules.in_layers(heights, [1, 2]), [2, 3] as Array[int])
	assert_eq(TurnRules.in_layers(heights, []), [] as Array[int])


func test_chain_multiplies_scrap_then_resets() -> void:
	var score := RunScore.new()
	score.crush([10, 20])
	assert_eq(score.scrap, 30)
	score.crush([10])
	assert_eq(score.scrap, 50)
	score.crush([10])
	assert_eq(score.scrap, 80)
	assert_eq(score.best_chain, 3)
	score.end_chain()
	score.crush([10])
	assert_eq(score.scrap, 90)
	assert_eq(score.chain, 1)
	assert_eq(score.best_chain, 3)


func test_settling_waits_for_landing_then_stillness_or_two_seconds() -> void:
	assert_false(TurnRules.is_settled(false, true, 1.0), "still in the air")
	assert_true(TurnRules.is_settled(true, true, 0.3))
	assert_false(TurnRules.is_settled(true, false, 1.9))
	assert_true(TurnRules.is_settled(true, false, 2.0))
	assert_true(TurnRules.is_settled(false, false, 5.0), "must never wait for ever")


func test_overflow() -> void:
	assert_eq(_rim(5.9, true), TurnRules.Rim.CLEAR)
	assert_eq(_rim(5.9, false), TurnRules.Rim.CLEAR)
	assert_eq(_rim(6.1, true), TurnRules.Rim.OVERFLOW)
	assert_eq(_rim(6.1, false, 4.9), TurnRules.Rim.WAIT)
	assert_eq(_rim(6.1, false, 5.0), TurnRules.Rim.OVERFLOW)
	assert_eq(TurnRules.check_rim(1.0, 0.0, true, 0.0), TurnRules.Rim.OVERFLOW, "escaped")


func _rim(top: float, still: bool, waited: float = 0.0) -> TurnRules.Rim:
	return TurnRules.check_rim(top if still else 0.0, 0.0 if still else top, false, waited)
