extends ShipTest
## The crew's ship: what each core changes, and how the screen and its buttons behave.

const _SIZES: Array[Vector2i] = [SHORT_PHONE, PHONE, Vector2i(1080, 2400)]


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
	tap(ship, ShipView.to_screen(Vector3(0, -0.7, 0), ship._view, ship._screen()))
	assert_eq(ship._room, &"", "a tap beside the rooms goes back")


func test_the_back_button_undoes_one_thing_at_a_time() -> void:
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"bridge")
	press(ship, "%Settings")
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
	tap(ship, ship._go.get_global_rect().get_center())
	assert_true(ship._chat._at == 0, "the chat does not take the tap")
	_catch_start(ship, press.bind(ship, "%Go"))
	assert_eq(Game.dump, 2)


func test_the_first_press_shows_how_to_play() -> void:
	Settings.seen_help = false
	var ship: Ship = await _open_ship()
	press(ship, "%Go")
	assert_true(ship._help.is_open())
	assert_false(ship._is_leaving)
	_catch_start(ship, ship._help.close)
	assert_eq(Game.dump, 0)


func test_a_tap_on_a_panel_does_not_move_the_chat_behind_it() -> void:
	_save_cores(1)
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	press(ship, "%Settings")
	await wait_seconds(0.4)
	tap(ship, Vector2(540, 960))
	assert_eq(ship._chat._at, 0)


func test_a_reset_turns_the_ship_dark_again() -> void:
	_save_cores(12, true)
	var ship: Ship = await _open_ship()
	assert_eq(ship._shown, 12)
	press(ship, "%Settings")
	ship._settings._reset_stars()
	ship._settings.close()
	assert_eq(_level_of(ship, &"hull"), 0)
	assert_eq(ship._sockets.filled(), 0)
	assert_false(ship._toilet.visible)
	assert_false(ship._engine.visible)
	assert_eq(ship._word.text, "DUMP 1")
	assert_eq((ship.get_node("%Stars") as Label).text, "0 / 36")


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
