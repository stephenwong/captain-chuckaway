extends GutTest
## Taps, chains, stars, winning and losing, with no physics.

# gdlint-ignore-next-line constant-name
const Next = LevelRun.Next


func test_each_tap_uses_one_and_starts_a_new_chain() -> void:
	var run := LevelRun.new(3)
	run.tap()
	assert_eq([run.taps_left, run.chain], [2, 1])
	run.chain_on()
	run.chain_on()
	assert_eq([run.taps_left, run.chain, run.best_chain], [2, 3, 3], "chains are free")
	run.tap()
	assert_eq([run.taps_left, run.chain, run.best_chain], [1, 1, 3])


func test_carries_on_while_there_is_something_to_tap() -> void:
	assert_eq(LevelRun.new(1).after_settling(true, false, 0.0), Next.TAP)


func test_loses_when_the_taps_run_out() -> void:
	var run := LevelRun.new(1)
	run.tap()
	assert_eq(run.after_settling(true, false, 0.0), Next.LOST)
	assert_true(run.is_over())


func test_a_core_falling_after_the_last_tap_gets_five_seconds() -> void:
	var run := LevelRun.new(1)
	run.tap()
	assert_eq(run.after_settling(true, true, 0.0), Next.WAIT)
	assert_eq(run.after_settling(false, true, 4.9), Next.WAIT)
	assert_eq(run.after_settling(true, true, 5.0), Next.LOST)


func test_wins_on_the_last_tap() -> void:
	var run := LevelRun.new(1)
	run.tap()
	run.core_out()
	assert_true(run.won)
	assert_eq(run.after_settling(false, false, 9.0), Next.WON)


func test_every_core_must_leave() -> void:
	var run := LevelRun.new(2, 2)
	run.tap()
	run.core_out()
	assert_false(run.won)
	assert_eq(run.after_settling(true, false, 0.0), Next.TAP)
	run.tap()
	assert_eq(run.after_settling(true, false, 0.0), Next.LOST, "one core is still inside")


func test_a_core_leaving_after_a_loss_changes_nothing() -> void:
	var run := LevelRun.new(1)
	run.tap()
	run.after_settling(true, false, 0.0)
	run.core_out()
	assert_false(run.won)
	assert_eq(run.after_settling(true, false, 0.0), Next.LOST)


func test_staying_for_the_treasure_after_the_core_is_out() -> void:
	var run := LevelRun.new(2, 1, true)
	run.tap()
	run.core_out()
	assert_true(run.won)
	assert_false(run.is_over(), "the treasure is still inside")
	assert_eq(run.after_settling(true, false, 0.0), Next.TAP)
	run.tap()
	assert_eq(run.after_settling(true, false, 0.0), Next.WON, "running out of taps cannot lose a win")
	assert_false(run.treasure_saved)


func test_the_treasure_alone_does_not_win() -> void:
	var run := LevelRun.new(2, 1, true)
	run.tap()
	run.treasure_out()
	assert_true(run.treasure_saved)
	assert_false(run.won)
	assert_eq(run.after_settling(true, false, 0.0), Next.TAP)
	run.tap()
	assert_eq(run.after_settling(true, false, 0.0), Next.LOST)


func test_both_leaving_in_one_turn_both_count() -> void:
	for core_first: bool in [true, false]:
		var run := LevelRun.new(3, 1, true)
		run.tap()
		if core_first:
			run.core_out()
			run.treasure_out()
		else:
			run.treasure_out()
			run.core_out()
		assert_eq([run.won, run.treasure_saved], [true, true])
		assert_eq(run.after_settling(true, false, 0.0), Next.WON)


func test_a_lost_treasure_is_not_saved_and_ends_a_win() -> void:
	var run := LevelRun.new(3, 1, true)
	run.treasure_lost()
	assert_eq(run.after_settling(true, false, 0.0), Next.TAP, "the core is still inside")
	run.core_out()
	assert_eq(run.after_settling(true, false, 0.0), Next.WON)
	assert_false(run.treasure_saved)


func test_leaving_ends_a_win_at_once_and_only_a_win() -> void:
	var run := LevelRun.new(3, 1, true)
	run.leave()
	assert_false(run.is_over())
	run.core_out()
	run.leave()
	assert_true(run.is_over())
	run.treasure_out()
	assert_false(run.treasure_saved, "too late")


func test_no_free_help_after_a_win() -> void:
	var run := LevelRun.new(3, 1, true)
	run.core_out()
	assert_eq(run.after_settling(false, false, 0.0), Next.WON)


func test_waits_for_a_treasure_falling_after_the_last_tap() -> void:
	for won_earlier: bool in [true, false]:
		var run := LevelRun.new(1, 1, true)
		if won_earlier:
			run.core_out()
		run.tap()
		if not won_earlier:
			run.core_out()
		assert_eq(run.after_settling(true, true, 0.0), Next.WAIT)
		run.treasure_out()
		assert_eq(run.after_settling(true, false, 1.0), Next.WON)
		assert_true(run.treasure_saved)


func test_waits_for_a_falling_treasure_when_nothing_can_be_tapped() -> void:
	var run := LevelRun.new(3, 1, true)
	run.core_out()
	assert_eq(run.after_settling(false, true, 0.0), Next.WAIT)
	assert_eq(run.after_settling(false, true, 5.0), Next.WON, "a treasure that never lands is missed")
	assert_false(run.treasure_saved)


func test_shakes_three_times_at_most_then_loses() -> void:
	var run := LevelRun.new(5)
	assert_eq(run.after_settling(false, false, 0.0), Next.SHAKE)
	assert_eq(run.after_settling(false, false, 0.0), Next.SHAKE)
	assert_eq(run.after_settling(false, false, 0.0), Next.MATCH_AND_SHAKE)
	assert_eq(run.after_settling(false, false, 0.0), Next.LOST)
	assert_eq(run.taps_left, 5, "shakes are free")


func test_finding_a_group_resets_the_shakes() -> void:
	var run := LevelRun.new(5)
	run.after_settling(false, false, 0.0)
	run.after_settling(false, false, 0.0)
	run.after_settling(true, false, 0.0)
	assert_eq(run.after_settling(false, false, 0.0), Next.SHAKE)


func test_settling_waits_for_stillness_or_a_limit() -> void:
	assert_false(LevelRun.is_settled(true, 0.1), "junk has not started to fall yet")
	assert_true(LevelRun.is_settled(true, 0.4))
	assert_false(LevelRun.is_settled(false, 2.4))
	assert_true(LevelRun.is_settled(false, 2.5), "must never wait for ever")


func test_stars_for_winning_taps_left_and_saving_the_treasure() -> void:
	assert_eq(_play(5, 1, true, true).stars(3), [true, true, true] as Array[bool])
	assert_eq(_play(3, 1, true, true).stars(3), [true, false, true] as Array[bool])
	assert_eq(_play(5, 1, true).stars(3), [true, true, false] as Array[bool])


func test_a_lost_game_earns_no_stars() -> void:
	assert_eq(_play(5, 6, false, true).stars(3), [false, false, false] as Array[bool])


func test_stars_are_kept_once_earned() -> void:
	var kept: Array[bool] = LevelRun.keep_stars([true, false, true], [true, true, false])
	assert_eq(kept, [true, true, true] as Array[bool])
	assert_eq(LevelRun.keep_stars([true, true, false], [false, false, false]), [true, true, false] as Array[bool])


## One tap with a chain of the given length, then the core drops out or does not.
func _play(taps: int, chain: int, wins: bool, saves: bool = false) -> LevelRun:
	var run := LevelRun.new(taps, 1, true)
	if saves:
		run.treasure_out()
	run.tap()
	for i: int in chain - 1:
		run.chain_on()
	if wins:
		run.core_out()
	return run
