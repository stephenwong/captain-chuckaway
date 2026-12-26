extends ShipTest
## Who speaks on the ship, when a chat starts by itself, and what is said by the way.


func test_the_whole_ship_button_ends_the_chat() -> void:
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"bridge")
	press(ship, "%Back")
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
	press(ship, "%Back")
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
	press(ship, "%Back")
	await wait_seconds(0.4)
	assert_eq(ship._room, &"", "it waits until the whole ship is back")
	assert_does_not_have(Settings.heard, "dump_1")
	await wait_seconds(1.0)
	assert_has(Settings.heard, "dump_1")


func test_a_tap_on_a_speech_mark_opens_its_chat() -> void:
	_save_cores(1)
	var ship: Ship = await _open_ship()
	await wait_process_frames(2)
	tap(ship, ship._mark.get_rect().get_center() - Vector2(0, 30))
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


func test_a_reset_during_a_chat_brings_the_welcome_back_after_it() -> void:
	_save_cores(2)
	var ship: Ship = await _open_ship()
	_tap_room(ship, &"engine")
	press(ship, "%Settings")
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
