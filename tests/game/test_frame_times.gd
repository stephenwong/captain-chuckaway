extends GutTest


func test_steady_frames() -> void:
	var speed := FrameTimes.new()
	for frame: int in 121:
		speed.add(frame * 20_000)
	assert_almost_eq(speed.lowest_average(), 50.0, 0.01)
	assert_almost_eq(speed.slowest_ms, 20.0, 0.01)


func test_a_slow_second_and_a_slow_frame_are_both_caught() -> void:
	var speed := FrameTimes.new()
	var now: int = 0
	for frame: int in 300:
		now += 40_000 if frame >= 100 and frame < 150 else 10_000
		speed.add(now)
	speed.add(now + 90_000)
	assert_almost_eq(speed.lowest_average(), 25.0, 0.6, "the slow second must not be averaged away")
	assert_almost_eq(speed.slowest_ms, 90.0, 0.01)


func test_a_short_run_still_gives_an_average() -> void:
	var speed := FrameTimes.new()
	assert_eq(speed.lowest_average(), 0.0)
	for frame: int in 5:
		speed.add(frame * 10_000)
	assert_almost_eq(speed.lowest_average(), 100.0, 0.01)
