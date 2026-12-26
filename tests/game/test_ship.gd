extends GutTest
## The crew's ship: the sums behind its view, what each core changes, and how the screen behaves.

const _SCENE: String = "res://game/ship/ship.tscn"
const _SIZES: Array[Vector2i] = [Vector2i(1080, 1920), Vector2i(1080, 2340), Vector2i(1080, 2400)]


func before_all() -> void:
	Settings.path = "user://test-settings.cfg"


func before_each() -> void:
	Settings.seen_help = true
	Settings.heard = ["first"]
	Ship._seen = -1


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.seen_help = false
	Settings.stars.clear()
	Settings.heard.clear()
	Ship._seen = -1
	if Curtain.is_running():
		Curtain._running.free()


## Saves some beaten dumps, and a golden toilet in the first of them.
func _save_cores(count: int, has_toilet: bool = false) -> void:
	Settings.stars.clear()
	for dump: int in count:
		Settings.stars[dump] = [true, false, has_toilet and dump == 0]
	Settings.save()


func _open_ship(size := Vector2i(1080, 1920)) -> Ship:
	Settings.save()
	var phone := SubViewport.new()
	phone.size = size
	phone.own_world_3d = true
	add_child_autofree(phone)
	var ship: Ship = (load(_SCENE) as PackedScene).instantiate()
	phone.add_child(ship)
	await wait_process_frames(3)
	return ship


func _tap(ship: Ship, at: Vector2) -> void:
	for is_down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = is_down
		touch.position = at
		ship.get_viewport().push_input(touch)


## Taps the middle of a room, wherever it is on the screen now.
func _tap_room(ship: Ship, room: StringName) -> void:
	var middle: Vector2 = ShipView.ROOMS[room].get_center()
	_tap(ship, ShipView.to_screen(Vector3(middle.x, middle.y, 0), ship._view, ship._screen()))


func _press(ship: Ship, button: String) -> void:
	(ship.get_node(button) as Button).pressed.emit()


func _back(ship: Ship) -> void:
	ship.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _end_slide(ship: Ship) -> void:
	if ship._slide != null:
		ship._slide.custom_step(1.0)


func _level_of(ship: Ship, room: StringName) -> int:
	return ship._rooms[room]._level


# The view.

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


# The pictures.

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


# The movement in the rooms.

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


# What the cores change.

func test_the_ship_at_each_stage_of_the_story() -> void:
	var levels: Dictionary[int, Array] = {
		0: [0, 0, 0, 0, 0, 0], 5: [1, 1, 1, 1, 1, 0], 6: [2, 1, 1, 1, 1, 0],
		11: [2, 2, 2, 2, 2, 1], 12: [2, 2, 2, 2, 2, 1],
	}
	for count: int in levels:
		for has_toilet: bool in [false, true]:
			_save_cores(count, has_toilet)
			Ship._seen = -1
			var ship: Ship = await _open_ship()
			var rooms: Array[StringName] = [&"bridge", &"engine", &"office", &"bathroom", &"lounge", &"hull"]
			assert_eq(rooms.map(func(room: StringName) -> int:
				return _level_of(ship, room)), levels[count], "%d cores" % count)
			assert_eq(ship._sockets.filled(), count)
			assert_eq(ship._toilet.visible, has_toilet and count > 0)
			assert_eq(ship._engine.visible, count == 12)
			ship.get_parent().free()


func test_dumps_beaten_out_of_order_light_the_same_rooms() -> void:
	Settings.stars[7] = [true, false, false]
	Settings.stars[3] = [true, true, false]
	var ship: Ship = await _open_ship()
	assert_eq(_level_of(ship, &"bridge"), 1)
	assert_eq(_level_of(ship, &"engine"), 1)
	assert_eq(_level_of(ship, &"office"), 0)
	assert_eq(ship._word.text, "DUMP 1", "the story still starts at the first dump")
	assert_false(ship._mark.visible, "and its chats wait for it")


func test_the_sockets_fill_row_by_row() -> void:
	assert_almost_eq(CoreSockets.place_of(0), Vector3(-2.3, 1.2, -1.5), Vector3.ONE * 0.001)
	assert_almost_eq(CoreSockets.place_of(3), Vector3(0.3, 1.2, -1.5), Vector3.ONE * 0.001)
	assert_almost_eq(CoreSockets.place_of(11), Vector3(0.3, 0.4, -1.5), Vector3.ONE * 0.001)


func test_a_new_core_drops_in_and_then_its_light_comes_on() -> void:
	_save_cores(1)
	Ship.remember_count()
	_save_cores(2)
	var ship: Ship = await _open_ship()
	assert_eq(ship._sockets.filled(), 1)
	assert_eq(_level_of(ship, &"engine"), 0)
	await wait_seconds(1.3)
	assert_eq(ship._sockets.filled(), 2)
	assert_eq(_level_of(ship, &"engine"), 1)
	assert_eq(Ship._seen, 2, "it is only news once")


func test_an_old_save_lights_up_within_three_seconds_and_is_welcomed_back() -> void:
	_save_cores(12)
	Settings.heard.clear()
	var ship: Ship = await _open_ship()
	assert_lt(ship._shown, 12)
	await wait_seconds(3.6)
	assert_eq(ship._shown, 12)
	assert_true(ship._chat.is_open())
	assert_has(Settings.heard, "first")


func test_a_core_whose_landing_was_missed_is_not_counted_twice() -> void:
	_save_cores(11)
	Settings.heard.clear()
	var ship: Ship = await _open_ship()
	# On one slow frame the wait can end while a core is still falling.
	ship._carry_on()
	ship._carry_on()
	assert_eq(ship._sockets.filled(), 1)
	await wait_seconds(3.6)
	assert_eq(ship._shown, 11)
	assert_eq(ship._sockets.filled(), 11)


func test_a_tap_finishes_the_lights_at_once() -> void:
	_save_cores(12)
	Settings.heard.clear()
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	assert_eq(ship._shown, 12)
	assert_eq(ship._sockets.filled(), 12)
	assert_eq(ship._room, &"", "that tap does nothing else")


# The screen.

func test_everything_fits_on_short_and_tall_phones() -> void:
	for size: Vector2i in _SIZES:
		var ship: Ship = await _open_ship(size)
		var screen := Rect2(Vector2.ZERO, size)
		for button: String in ["%Go", "%Dumps", "%Surprise", "%Help", "%Settings"]:
			assert_true(screen.encloses((ship.get_node(button) as Control).get_global_rect()), button)
		var top: float = ship._top_bar.get_global_rect().end.y
		var bottom: float = ship._go.get_global_rect().position.y
		var corner: Vector2 = ShipView.to_screen(Vector3(-3.1, 7.15, 0), ship._view, size)
		var other: Vector2 = ShipView.to_screen(Vector3(3.1, -0.35, 0), ship._view, size)
		assert_true(Rect2(0, top, size.x, bottom - top).encloses(Rect2(corner, other - corner)), "the ship")
		for room: StringName in ShipView.ROOMS:
			ship._show_room(room)
			_end_slide(ship)
			var place: Rect2 = ShipView.ROOMS[room]
			corner = ShipView.to_screen(Vector3(place.position.x, place.end.y, 0), ship._view, size)
			other = ShipView.to_screen(Vector3(place.end.x, place.position.y, 0), ship._view, size)
			var above_chat := Rect2(0, top, size.x, ship._chat.position.y - top)
			assert_true(above_chat.encloses(Rect2(corner, other - corner)), room)
		await wait_process_frames(2)
		assert_true(screen.encloses(ship._back.get_global_rect()), "the way back")
		assert_false(ship._back.get_global_rect().intersects((ship.get_node("%Settings") as Control).get_global_rect()))
		assert_lt(ship._chat.get_rect().end.y, bottom)


func test_the_big_button_names_the_next_dump() -> void:
	_save_cores(2)
	var ship: Ship = await _open_ship()
	assert_eq(ship._word.text, "DUMP 3")
	assert_eq((ship.get_node("%Next") as Label).text, "Throne Room")
	_save_cores(12)
	ship = await _open_ship()
	assert_eq(ship._word.text, "SURPRISE")


func test_a_tap_visits_a_room_and_wakes_who_lives_there() -> void:
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"office")
	assert_eq(ship._room, &"office")
	assert_true(ship._chat.is_open())
	assert_eq(ship._chat._lines[0].who, &"clause")
	await wait_process_frames(2)
	assert_true(ship._crew[&"clause"].is_playing(&"tapped"))
	_end_slide(ship)
	ship._chat.close()
	_tap(ship, ShipView.to_screen(Vector3(0, -0.7, 0), ship._view, ship._screen()))
	assert_eq(ship._room, &"", "a tap beside the rooms goes back")


func test_the_whole_ship_button_ends_the_chat() -> void:
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"bridge")
	_press(ship, "%Back")
	assert_false(ship._chat.is_open())
	assert_eq(ship._room, &"")


func test_only_the_oldest_chat_is_offered_and_only_once() -> void:
	_save_cores(2)
	var ship: Ship = await _open_ship()
	assert_true(ship._mark.visible)
	var first: Dictionary = Story.chat_for(&"clause", 2, Settings.heard)
	assert_eq(first.id, "dump_1")
	_tap_room(ship, &"office")
	assert_eq(ship._chat._lines.size(), (first.lines as Array).size())
	assert_has(Settings.heard, "dump_1")
	await wait_process_frames(2)
	assert_false(ship._mark.visible, "the mark waits until the chat is over")


func test_a_new_core_brings_its_chat_without_a_tap() -> void:
	_save_cores(1)
	Settings.hear("dump_1")
	Ship.remember_count()
	_save_cores(2)
	var ship: Ship = await _open_ship()
	await wait_seconds(0.5)
	assert_false(ship._chat.is_open(), "the lights come first")
	await wait_seconds(1.8)
	assert_eq(ship._shown, 2)
	assert_true(ship._chat.is_open())
	assert_eq(ship._room, &"office", "the camera goes to whoever speaks")
	assert_has(Settings.heard, "dump_2")
	assert_eq(ship._chat._heading.text, "Back from The Sofa Situation")
	ship._chat.close()
	assert_eq(ship._room, &"", "the whole ship comes back")


## Reads the chat that is open to its end.
func _hear_out(ship: Ship) -> void:
	while not ship._chat.is_at_end():
		ship._chat.next()
	ship._chat.next()


## A player can miss a chat by starting the next dump too soon, or from the list on the title.
func test_waiting_chats_follow_each_other_until_one_names_the_dump_on_the_button() -> void:
	for heard: PackedStringArray in [["first"], []] as Array[PackedStringArray]:
		_save_cores(3)
		Settings.heard = heard
		var ship: Ship = await _open_ship()
		var last: String = ""
		for turn: int in 4 - heard.size():
			await wait_until(ship._chat.is_open, 4.0)
			last = ship._chat._lines[-1].words
			_hear_out(ship)
			assert_eq(ship._room, &"", "the whole ship is seen in between")
		assert_eq(Array(Settings.heard), ["first", "dump_1", "dump_2", "dump_3"])
		assert_string_contains(last, (ship.get_node("%Next") as Label).text)
		await wait_seconds(1.2)
		assert_false(ship._chat.is_open())
		ship.get_parent().free()


func test_after_a_skip_the_other_chats_wait_for_a_tap() -> void:
	_save_cores(3)
	var ship: Ship = await _open_ship()
	await wait_until(ship._chat.is_open, 4.0)
	assert_eq(Array(Settings.heard), ["first", "dump_1"], "the oldest first")
	ship._chat.close()
	await wait_seconds(1.2)
	assert_false(ship._chat.is_open())
	assert_true(ship._mark.visible)
	_tap_room(ship, &"lounge")
	_hear_out(ship)
	_press(ship, "%Back")
	await wait_seconds(1.2)
	assert_false(ship._chat.is_open(), "a line by the way does not start them again")


func test_a_chat_does_not_pull_the_player_out_of_a_room() -> void:
	_save_cores(1)
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	ship._chat.close()
	await wait_seconds(1.2)
	assert_eq(ship._room, &"engine")
	assert_does_not_have(Settings.heard, "dump_1")
	_press(ship, "%Back")
	await wait_seconds(0.4)
	assert_eq(ship._room, &"", "it waits until the whole ship is back")
	assert_does_not_have(Settings.heard, "dump_1")
	await wait_seconds(1.0)
	assert_has(Settings.heard, "dump_1")


func test_a_tap_on_a_speech_mark_opens_its_chat() -> void:
	_save_cores(1)
	var ship: Ship = await _open_ship()
	await wait_process_frames(2)
	_tap(ship, ship._mark.get_rect().get_center() - Vector2(0, 30))
	assert_eq(ship._room, &"office")
	assert_has(Settings.heard, "dump_1")


func test_empty_rooms_have_something_to_say() -> void:
	var ship: Ship = await _open_ship()
	for room: StringName in [&"lounge", &"bathroom"]:
		_tap_room(ship, room)
		assert_eq(ship._chat._lines[0].who, &"pip")
		ship._chat.close()
		_end_slide(ship)


func test_the_toilet_has_its_chat_first_and_then_flushes() -> void:
	_save_cores(1, true)
	var ship: Ship = await _open_ship()
	assert_true(ship._toilet_mark.visible)
	_tap_room(ship, &"bathroom")
	assert_has(Settings.heard, "toilet")
	ship._chat.close()
	_end_slide(ship)
	assert_null(ship._toilet._flush)
	_tap_room(ship, &"bathroom")
	assert_not_null(ship._toilet._flush)
	assert_false(ship._chat.is_open())


func test_spare_lines_start_again_after_the_ending() -> void:
	_save_cores(12)
	Settings.heard = ["first"]
	for dump: int in range(1, 12):
		Settings.heard.append("dump_%d" % dump)
	var ship: Ship = await _open_ship()
	ship._turns[&"clause"] = 2
	var last: Dictionary = {}
	for who: StringName in Ship._STANDS:
		if not Story.chat_for(who, 12, Settings.heard).is_empty():
			last = Story.chat_for(who, 12, Settings.heard)
	ship._start_chat(last)
	assert_eq(last.id, "dump_12")
	ship._chat.close()
	_tap_room(ship, &"office")
	assert_eq(ship._chat._lines[0], Story.spare_line(&"clause", 0, Settings.heard))


func test_the_back_button_undoes_one_thing_at_a_time() -> void:
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"bridge")
	_press(ship, "%Settings")
	assert_true(ship._settings.is_open())
	_back(ship)
	assert_false(ship._settings.is_open())
	assert_true(ship._chat.is_open())
	_back(ship)
	assert_false(ship._chat.is_open())
	assert_eq(ship._room, &"bridge")
	_back(ship)
	assert_eq(ship._room, &"")
	assert_false(ship._is_leaving)


func test_back_on_the_whole_ship_leads_to_the_title_once() -> void:
	var ship: Ship = await _open_ship()
	_catch_start(ship, _back.bind(ship))
	assert_eq(Curtain._running._scene, Curtain.TITLE)
	await wait_process_frames(2)
	_back(ship)
	assert_false(Curtain.is_running(), "a second press does nothing")


func test_the_first_visit_is_dark_and_the_captain_says_hello_once() -> void:
	Settings.heard.clear()
	Settings.seen_help = false
	var ship: Ship = await _open_ship()
	assert_eq(_level_of(ship, &"bridge"), 0)
	assert_false(ship._chat.is_open())
	await wait_seconds(0.5)
	assert_false(ship._chat.is_open(), "the whole ship is seen first")
	await wait_seconds(0.6)
	assert_true(ship._chat.is_open())
	assert_eq(Array(Settings.heard), ["first"])
	ship._chat.close()
	assert_eq(ship._room, &"", "the whole ship comes back")
	await wait_seconds(0.5)
	assert_false(ship._chat.is_open())


## Stops before the scene really changes, which would take the tests with it.
func _catch_start(ship: Ship, press: Callable) -> void:
	press.call()
	assert_true(ship._is_leaving)
	assert_true(Curtain.is_running())
	Curtain._running.queue_free()


func test_the_big_button_starts_the_dump_while_a_chat_is_open() -> void:
	_save_cores(2)
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	assert_true(ship._chat.is_open())
	_tap(ship, ship._go.get_global_rect().get_center())
	assert_true(ship._chat._at == 0, "the chat does not take the tap")
	_catch_start(ship, _press.bind(ship, "%Go"))
	assert_eq(Game.dump, 2)


func test_the_first_press_shows_how_to_play() -> void:
	Settings.seen_help = false
	var ship: Ship = await _open_ship()
	_press(ship, "%Go")
	assert_true(ship._help.is_open())
	assert_false(ship._is_leaving)
	_catch_start(ship, ship._help.close)
	assert_eq(Game.dump, 0)


func test_a_tap_on_a_panel_does_not_move_the_chat_behind_it() -> void:
	_save_cores(1)
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	_press(ship, "%Settings")
	await wait_seconds(0.4)
	_tap(ship, Vector2(540, 960))
	assert_eq(ship._chat._at, 0)


func test_a_reset_turns_the_ship_dark_again() -> void:
	_save_cores(12, true)
	var ship: Ship = await _open_ship()
	assert_eq(ship._shown, 12)
	_press(ship, "%Settings")
	ship._settings._reset_stars()
	ship._settings.close()
	assert_eq(_level_of(ship, &"hull"), 0)
	assert_eq(ship._sockets.filled(), 0)
	assert_false(ship._toilet.visible)
	assert_false(ship._engine.visible)
	assert_eq(ship._word.text, "DUMP 1")
	assert_eq((ship.get_node("%Stars") as Label).text, "0 / 36")


func test_a_reset_during_a_chat_brings_the_welcome_back_after_it() -> void:
	_save_cores(2)
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	_press(ship, "%Settings")
	ship._settings._reset_stars()
	ship._settings.close()
	await wait_seconds(0.5)
	assert_true(ship._chat.is_open(), "the old chat stays until it is closed")
	assert_eq(Settings.heard.size(), 0)
	ship._chat.close()
	await wait_seconds(0.5)
	assert_true(ship._chat.is_open())
	assert_eq(Array(Settings.heard), ["first"])
	ship._chat.close()
	assert_eq(ship._room, &"")


func test_the_ship_has_two_suns_and_the_backdrop_has_none() -> void:
	var ship: Ship = await _open_ship()
	var suns: Array[Node] = ship.find_children("*", "DirectionalLight3D", true, false).filter(
		func(lamp: DirectionalLight3D) -> bool: return lamp.is_visible_in_tree() and lamp.get_viewport() == ship.get_viewport())
	assert_eq(suns.size(), 2)


func test_the_golden_toilet_wears_its_hat_only_when_festive() -> void:
	var ship: Ship = await _open_ship()
	Settings.festive_on = false
	ship._toilet.apply_festive()
	assert_false(ship._toilet._hat.visible)
	Settings.festive_on = true
	ship._toilet.apply_festive()
	assert_true(ship._toilet._hat.visible)
