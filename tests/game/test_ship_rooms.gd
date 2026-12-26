extends ShipTest
## The sums behind the view of the ship, and the pictures and movement in its rooms.


func test_a_place_fits_the_middle_of_the_free_space() -> void:
	var screen := Vector2(1080, 1920)
	var free := Rect2(0, 200, 1080, 1000)
	var view: Vector3 = ShipView.fit(ShipView.WHOLE, free, screen)
	var corner: Vector2 = ShipView.to_screen(Vector3(-3.2, 7.2, 0), view, screen)
	var other: Vector2 = ShipView.to_screen(Vector3(3.2, -0.4, 0), view, screen)
	assert_almost_eq(corner.y, 200.0, 0.1)
	assert_almost_eq(other.y, 1200.0, 0.1)
	assert_almost_eq((corner.x + other.x) / 2.0, 540.0, 0.1)


func test_a_view_never_comes_closer_than_the_pictures_allow() -> void:
	var view: Vector3 = ShipView.fit(Rect2(0, 0, 1, 1), Rect2(0, 0, 1080, 1080), Vector2(1080, 1920))
	assert_almost_eq(view.z, 1.0 / 360.0, 0.00001)


func test_a_finger_finds_the_room_under_it() -> void:
	var screen := Vector2(1080, 2340)
	for near: StringName in ShipView.ROOMS:
		var view: Vector3 = ShipView.fit(ShipView.ROOMS[near], Rect2(0, 200, 1080, 700), screen)
		for room: StringName in ShipView.ROOMS:
			var place: Rect2 = ShipView.ROOMS[room].grow(-0.05)
			for corner: Vector2 in [place.position, place.end, place.get_center()]:
				var finger: Vector2 = ShipView.to_screen(Vector3(corner.x, corner.y, 0), view, screen)
				assert_eq(ShipView.room_at(ShipView.to_ship(finger, view, screen)), room)
	assert_eq(ShipView.room_at(Vector2(-2.8, 6)), &"", "the hull is not a room")


func test_a_card_further_back_still_looks_the_same() -> void:
	var screen := Vector2(1080, 1920)
	var view: Vector3 = ShipView.fit(ShipView.WHOLE, Rect2(0, 0, 1080, 1300), screen)
	for place: Rect2 in ShipView.ROOMS.values():
		var there: Rect2 = ShipView.pushed_back(place, -1.6)
		assert_almost_eq(there.size.x, place.size.x * 1.1, 0.0001)
		var near: Vector2 = ShipView.to_screen(Vector3(place.end.x, place.end.y, 0), view, screen)
		var far: Vector2 = ShipView.to_screen(Vector3(there.end.x, there.end.y, -1.6), view, screen)
		assert_almost_eq(near, far, Vector2.ONE * 0.01)


## The camera is set up by the same sums as the taps, so both must agree.
func test_the_camera_shows_things_where_the_sums_say() -> void:
	var ship: Ship = await _open_ship()
	for at: Vector3 in [Vector3(-1.9, 6.8, 0), Vector3(1.75, 1.0, -0.8), Vector3(-2.3, 1.2, -1.5)]:
		assert_almost_eq(ship._camera.unproject_position(at), ShipView.to_screen(at, ship._view, ship._screen()), Vector2.ONE)


func test_every_picture_is_packed_for_phones() -> void:
	for folder: String in ["res://game/ship/pictures/", "res://game/ui/pip/", "res://game/ui/clause/"]:
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(".import"):
				continue
			var picture: Image = (load(folder + file) as Texture2D).get_image()
			assert_true(picture.is_compressed(), file)
			assert_true(picture.has_mipmaps(), "%s has small copies" % file)


func test_a_missing_picture_is_replaced_by_the_one_below_it() -> void:
	assert_eq(ShipRoom.pick(2, [0, 1, 2]), Vector2i(2, 0))
	assert_eq(ShipRoom.pick(2, [0, 1]), Vector2i(1, 1))
	assert_eq(ShipRoom.pick(2, [0]), Vector2i(0, 2))
	assert_eq(ShipRoom.pick(1, [0, 2]), Vector2i(0, 1))
	assert_eq(ShipRoom.pick(0, [1, 2]), Vector2i(-1, 0))
	for level: int in 3:
		assert_eq(ShipRoom.pick(level, []), Vector2i(-1, level))


func _room_with(room: StringName, levels: Array) -> ShipRoom:
	var pictures: Dictionary[int, Texture2D] = {}
	for level: int in levels:
		pictures[level] = PlaceholderTexture2D.new()
	var made := ShipRoom.new()
	made.furnish(room, pictures)
	add_child_autofree(made)
	return made


func test_every_level_of_a_room_looks_different_with_any_pictures() -> void:
	for levels: Array in [[0, 1, 2], [0, 1], [0], []]:
		var room: ShipRoom = _room_with(&"lounge", levels)
		var seen: Array[Array] = []
		for count: int in [4, 5, 10]:
			room.show_count(count)
			var look: Array = [room._back.get_shader_parameter(&"after"), room._back.get_shader_parameter(&"light_after")]
			if levels.is_empty():
				look[0] = null
			assert_does_not_have(seen, look, "cores %d with pictures %s" % [count, levels])
			seen.append(look)


func test_the_hull_keeps_its_lit_picture_for_the_last_core() -> void:
	var hull: ShipRoom = _room_with(ShipRoom.HULL, [0, 1])
	hull.show_count(10)
	var dark: Variant = hull._back.get_shader_parameter(&"after")
	hull.show_count(11)
	var lit: Variant = hull._back.get_shader_parameter(&"after")
	assert_ne(dark, lit)
	hull.show_count(12)
	assert_eq(hull._back.get_shader_parameter(&"after"), lit)
	assert_eq(hull._back.get_shader_parameter(&"light_after"), 1.0, "it is not made brighter")


func test_a_missing_hull_is_a_frame_with_five_openings() -> void:
	var hull: ShipRoom = _room_with(ShipRoom.HULL, [])
	assert_eq(hull._back.shader, ShipRoom._FRAME)
	assert_eq((hull._back.get_shader_parameter(&"rooms") as Array).size(), 5)
	hull.show_count(10)
	var dark: float = hull._back.get_shader_parameter(&"light_after")
	hull.show_count(11)
	assert_gt(hull._back.get_shader_parameter(&"light_after") as float, dark)


## A room as the ship makes it, already showing this many cores.
func _finished_room(room: StringName, count: int) -> MovingRoom:
	var made := ShipRoom.create(room) as MovingRoom
	add_child_autofree(made)
	made.show_count(count)
	return made


func test_a_room_moves_only_once_everything_in_it_is_on() -> void:
	var last_steps: Dictionary[StringName, int] = {&"bridge": 6, &"engine": 7, &"bathroom": 9, &"lounge": 10, ShipRoom.HULL: 12}
	for room: StringName in last_steps:
		var before: MovingRoom = _finished_room(room, last_steps[room] - 1)
		assert_false(before._mover.visible, "%s is still" % room)
		before.show_count(last_steps[room])
		await wait_seconds(0.8)
		assert_true(before._mover.visible, "%s starts to move" % room)
		assert_almost_eq(before._motion.get_shader_parameter(&"amount") as float, 1.0, 0.01)
		before.show_count(0)
		await wait_seconds(0.7)
		assert_false(before._mover.visible, "%s stops after a reset" % room)
		assert_true(_finished_room(room, last_steps[room])._mover.visible, "%s moves from the start" % room)


func test_the_movement_is_one_flat_draw_that_stays_inside_the_room() -> void:
	for room: StringName in [&"bridge", &"engine", &"bathroom", &"lounge"]:
		var made: MovingRoom = _finished_room(room, 12)
		assert_eq(made._mover.mesh.get_surface_count(), 1, room)
		var card: Rect2 = ShipView.pushed_back(ShipView.ROOMS[room], -1.6)
		var part: AABB = made._mover.mesh.get_aabb()
		assert_true(card.encloses(Rect2(part.position.x, part.position.y, part.size.x, part.size.y)), room)


func test_the_last_old_core_stays_clear_of_the_movement() -> void:
	var made: MovingRoom = _finished_room(&"engine", 12)
	var part: AABB = made._mover.mesh.get_aabb()
	assert_lt(ShipView.to_screen(part.end + Vector3(0, 0, -1.6), Vector3(0, 0, 1.0), Vector2.ZERO).x, -2.7 + 295.0 / 360.0)


func test_a_room_with_a_picture_missing_stays_still() -> void:
	for room: StringName in [&"bridge", &"engine", &"bathroom", &"lounge", ShipRoom.HULL]:
		var still: MovingRoom = (load("res://game/ship/rooms/%s.gd" % room) as GDScript).new()
		still.furnish(room, {0: PlaceholderTexture2D.new()})
		add_child_autofree(still)
		still.show_count(0)
		still.show_count(12)
		assert_null(still._mover, room)


## If this were switched off too late, the sockets would start at the middle of the ship for a moment.
func test_nothing_on_the_ship_is_smoothed_between_physics_steps() -> void:
	var ship: Ship = await _open_ship()
	assert_eq(ship.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF)
	assert_false(ship._sockets.is_physics_interpolated())
	var fresh: MenuScreen = autofree(MenuScreen.new())
	assert_eq(fresh.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "before anything is added to it")
