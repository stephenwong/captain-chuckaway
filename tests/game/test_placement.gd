extends GutTest
## Movement limits and turns that follow the camera.


func test_piece_stays_inside_the_hold_edges() -> void:
	var half := Vector3(1.3, 0.3, 0.3)
	assert_almost_eq(
		Placement.clamp_to_hold(Vector2(9, -9), half, 2.0), Vector2(0.7, -1.7), Vector2.ONE * 0.001
	)
	assert_eq(Placement.clamp_to_hold(Vector2(0.2, 0.1), half, 2.0), Vector2(0.2, 0.1))


func test_piece_wider_than_the_hold_is_centred() -> void:
	assert_eq(Placement.clamp_to_hold(Vector2(1, 1), Vector3(3, 1, 3), 2.0), Vector2.ZERO)


func test_tipping_moves_the_top_away_from_the_camera_in_every_view() -> void:
	for view: int in 4:
		var away: Vector3 = -Placement.view_basis(view).z
		var top: Vector3 = Placement.tip(Basis.IDENTITY, view) * Vector3.UP
		assert_almost_eq(top, away, Vector3.ONE * 0.0001)


func test_spinning_keeps_the_piece_level() -> void:
	var turned: Basis = Placement.spin(Basis.IDENTITY)
	assert_almost_eq(turned * Vector3.UP, Vector3.UP, Vector3.ONE * 0.0001)
	assert_almost_eq(absf((turned * Vector3.RIGHT).z), 1.0, 0.0001)


func test_many_turns_do_not_drift() -> void:
	var turned := Basis.IDENTITY
	for i: int in 400:
		turned = Placement.tip(Placement.spin(turned), i % 4)
	for axis: Vector3 in [turned.x, turned.y, turned.z]:
		assert_eq(axis, axis.round())
