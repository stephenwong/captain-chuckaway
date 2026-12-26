extends GutTest
## The room kept clear for the camera hole and the rounded corners.


func test_the_gaps_are_counted_in_the_pixels_of_the_picture() -> void:
	# A window of 1440 by 3120 that shows a picture 1080 wide, so everything shrinks to three quarters.
	var safe := Rect2(0, 120, 1440, 2960)
	assert_eq(SafeArea.between(safe, Vector2(1440, 3120), 1080.0), Vector4(0, 90, 0, 30))
	assert_eq(SafeArea.between(Rect2(40, 0, 1360, 3120), Vector2(1440, 3120), 1080.0), Vector4(30, 0, 30, 0))


func test_a_computer_only_gets_the_edge() -> void:
	var margins := MarginContainer.new()
	add_child_autofree(margins)
	assert_eq(SafeArea.fit(margins, 44.0), Vector4.ONE * 44.0)
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		assert_eq(margins.get_theme_constant(side), 44)
