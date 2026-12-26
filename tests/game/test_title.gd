extends GameTest
## The title screen: its layout, its panels, and the way from it to the ship or a dump.


func _open_title(size: Vector2i = PHONE) -> Title:
	return open_screen(Curtain.TITLE, size)


func test_the_snow_stays_off_when_the_saved_switch_is_off() -> void:
	Settings.festive_on = false
	Settings.save()
	# This is how the game starts, before anything is read.
	Settings.festive_on = true
	var title: Title = _open_title()
	var snow: Array = title._logo._letters.map(func(letter: Node3D) -> bool: return letter.get_child(0).visible)
	assert_false(snow.has(true), "no snow on the letters")
	assert_null((title.get_node("%Backdrop") as Backdrop)._scenery._snow, "none in the sky")
	Settings.festive_on = true


func test_everything_fits_on_short_and_tall_phones() -> void:
	for size: Vector2i in [Vector2i(1080, 1920), Vector2i(1080, 2340), Vector2i(1080, 2400)]:
		var title: Title = _open_title(size)
		await wait_process_frames(3)
		var screen := Rect2(Vector2.ZERO, size)
		for button: String in ["%Play", "%Dumps", "%Surprise", "%Help", "%Settings"]:
			assert_true(screen.encloses((title.get_node(button) as Control).get_global_rect()), button)


func test_play_leads_to_the_ship_on_the_first_visit_and_every_other() -> void:
	for has_progress: bool in [false, true]:
		Settings.seen_help = has_progress
		if has_progress:
			beat([0, 1])
		var title: Title = _open_title()
		await wait_process_frames(2)
		press(title, "%Play")
		assert_false((title.get_node("%HelpPanel") as Control).visible, "the ship explains the game")
		press(title, "%Play")
		assert_eq(caught(), Curtain.SHIP)


func test_the_shortcuts_still_go_straight_to_a_dump() -> void:
	var title: Title = _open_title()
	press(title, "%Surprise")
	assert_eq(Game.dump, Dumps.SURPRISE)
	assert_eq(caught(), Curtain.GAME)
	title = _open_title()
	title._picker.picked.emit(4)
	assert_eq(Game.dump, 4)
	assert_eq(caught(), Curtain.GAME)


## Setting Curtain.home to the title puts everything back to how it was before the ship.
func test_play_starts_the_dump_when_home_is_the_title() -> void:
	Curtain.home = Curtain.TITLE
	beat([0])
	var title: Title = _open_title()
	await wait_process_frames(2)
	press(title, "%Play")
	assert_true(title._help.is_open(), "the first press explains the game")
	assert_eq(caught(), "")
	title._help.close()
	assert_eq(Game.dump, 1, "then it carries on to the dump")
	assert_eq(caught(), Curtain.GAME)
	title = _open_title()
	press(title, "%Play")
	assert_eq(caught(), Curtain.GAME, "it only explains once")


func test_the_ship_opens_through_the_curtain_and_the_new_core_is_news() -> void:
	Settings.seen_help = true
	Settings.heard = ["first"]
	beat([0])
	_open_title()
	# Beaten from the title's own list, before the ship was ever opened.
	beat([3])
	Curtain.go(Curtain.SHIP)
	await wait_until(func() -> bool: return not Curtain.is_shut(), 20.0)
	var ship := get_tree().current_scene as Ship
	assert_not_null(ship)
	for model: GeometryInstance3D in ship.find_children("*", "GeometryInstance3D", true, false):
		assert_ne(model.layers, 0, "%s can be seen" % model.get_path())
	assert_eq(ship._shown, 1, "the last light waits until the curtain opens")
	await wait_until(func() -> bool: return ship._shown == 2, 5.0)
	assert_eq(ship._shown, 2)
	get_tree().current_scene = null
	ship.free()


func test_back_closes_a_panel() -> void:
	var title: Title = _open_title()
	await wait_process_frames(2)
	press(title, "%Settings")
	var closed: Array[bool] = []
	title.get_node("%SettingsPanel").connect(&"closed", func() -> void: closed.append(true))
	title.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(closed.size(), 1)


func test_the_dump_to_continue_is_named_once_there_is_progress() -> void:
	var title: Title = _open_title()
	assert_false((title.get_node("%Next") as Control).visible)
	beat([0, 1])
	title = _open_title()
	assert_eq((title.get_node("%Next") as Label).text, "Dump 3: Throne Room")
	assert_true((title.get_node("%Next") as Control).visible)


func test_a_dump_already_beaten_is_never_named_as_the_next() -> void:
	beat([0, 1, 2])
	var title: Title = _open_title()
	assert_eq((title.get_node("%Next") as Label).text, "Dump 4: Crate Expectations")
	beat(range(12))
	title = _open_title()
	assert_eq((title.get_node("%Next") as Label).text, "Surprise Pile")


func test_the_core_can_be_poked_but_not_through_a_panel() -> void:
	var title: Title = _open_title()
	await wait_seconds(1.5)
	var toys: ToyDrift = title.get_node("%Toys")
	watch_signals(toys)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = (title.get_node("%Camera") as Camera3D).unproject_position(toys.global_position)
	title.get_viewport().push_input(touch)
	assert_signal_emit_count(toys, "poked", 1)
	press(title, "%Help")
	title.get_viewport().push_input(touch)
	assert_signal_emit_count(toys, "poked", 1)


## Without this, a second tap on Home locked the title for good.
func test_play_still_works_after_a_tap_while_the_curtain_opens() -> void:
	Settings.seen_help = true
	var title: Title = _open_title()
	Curtain._running = Curtain.new()
	press(title, "%Play")
	assert_false(title._is_leaving)
	Curtain._running.free()


func test_the_captain_tells_the_story() -> void:
	var title: Title = _open_title()
	await wait_process_frames(3)
	var captain: CaptainTalk = title.get_node("%Captain")
	assert_string_contains(captain.words, "glowing cores")
	assert_lt(title._logo_home.y, 6.0)
	assert_true(Rect2(0, 0, 1080, 2340).encloses(captain._bubble.get_global_rect()))
