extends PlayTest
## What the crew say before and after a dump, the stars that are kept, and where the buttons lead.


func test_going_home_keeps_the_stars_won_so_far() -> void:
	game.free()
	Game.choose(0)
	_start_game()
	await _wait_for_turn()
	_drop_core()
	await wait_physics_frames(3)
	await _wait_for_turn()
	game._keep_stars()
	assert_eq(Settings.stars_for(0), [true, true, false])
	assert_eq(Story.next_dump(), 1, "Play goes on to the next dump")


func test_home_is_the_ship_from_the_menu_and_the_results() -> void:
	for button: String in ["%Home", "%HomeAgain"]:
		press(game, button)
		assert_eq(caught(), Curtain.SHIP)
	Curtain.home = Curtain.TITLE
	press(game, "%HomeAgain")
	assert_eq(caught(), Curtain.TITLE)


func test_next_goes_straight_on_without_the_ship() -> void:
	beat(range(4))
	Game.dump = 3
	press(game, "%Next")
	assert_eq(Game.dump, 4)
	assert_eq(caught(), Curtain.GAME)
	Game.choose(Dumps.SURPRISE)
	press(game, "%Next")
	assert_eq(Game.dump, Dumps.SURPRISE)
	assert_eq(caught(), Curtain.GAME)


## Starts a dump on a phone of this height, for someone who has played before.
func _open_dump(dump: int, tall: int = 2400) -> void:
	game.free()
	Settings.seen_help = true
	Game.choose(dump)
	game = open_screen(Curtain.GAME, Vector2i(1080, tall))


func test_the_captain_introduces_a_dump_until_the_first_touch() -> void:
	for dump: int in [Dumps.SURPRISE, 4]:
		_open_dump(dump)
		var intro: Control = game.hud._intro
		assert_true(intro.visible)
		assert_eq(game.hud._intro_words.text.replace("\u00a0", " "), CrewLines.before(dump, false).words)
		await wait_seconds(1.2)
		assert_true(intro.visible)
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = intro.get_global_rect().get_center()
		watch_signals(game.camera)
		game.get_viewport().push_input(touch)
		assert_signal_emitted(game.camera, "touched", "the pile gets the touch as well")
		await wait_seconds(0.4)
		assert_false(intro.visible)


func test_the_captain_stops_by_himself() -> void:
	_open_dump(1)
	await wait_seconds(4.5)
	assert_false(game.hud._intro.visible)


func test_the_introduction_never_covers_the_name_of_the_dump() -> void:
	for tall: int in [1920, 2400]:
		_open_dump(11, tall)
		await wait_seconds(1.6)
		var place: Rect2 = game.hud._intro.get_global_rect()
		assert_lt(place.end.y, (game.get_node("%DumpTitle") as Control).get_global_rect().position.y)
		assert_true(Rect2(0, 0, 1080, tall).encloses(place))


func test_the_captain_waits_for_the_curtain_to_open() -> void:
	Curtain._running = Curtain.new()
	_open_dump(1)
	assert_false(game.hud._intro.visible)
	Curtain._running._is_blocking = false
	await wait_process_frames(3)
	assert_true(game.hud._intro.visible)
	Curtain._running.free()


func test_pip_gives_the_first_lesson_in_place_of_the_captain() -> void:
	_open_dump(0)
	assert_false(game.hud._intro.visible)
	var help: HelpHint = game.hud._help
	assert_true(help.visible)
	var old_words: String = "Tap 3 or more matching\npieces that touch"
	if CaptainTalk.find_face(&"pip", &"tired") == null:
		assert_eq(help._words.text, old_words, "nothing changes without her portrait")
	help._show_teacher(PlaceholderTexture2D.new())
	assert_eq(help._words.text, CrewLines.hint(&"hint_tap").words)


func _finished_run(stars: Array[bool]) -> LevelRun:
	var run := LevelRun.new(10, 1, true)
	run.tap()
	if stars[0]:
		run.core_out()
	if stars[2]:
		run.treasure_out()
	return run


func test_the_results_say_what_the_new_core_switched_on() -> void:
	beat([0, 5])
	_open_dump(1)
	var stars: Array[bool] = [true, true, false]
	Settings.earn(1, stars)
	game.hud.show_result(_finished_run(stars), stars, 5, true, false, false)
	await wait_process_frames(2)
	var talk: CaptainTalk = game.hud._result._talk
	assert_true(talk.visible)
	assert_eq([talk.who, talk.words], [&"clause", Story.news(3).words], "the third core, as a later dump was beaten early")
	# The same dump again is not news, once the ship has told its part of the story.
	Settings.heard = ["first", "dump_1", "dump_2"]
	_open_dump(1)
	game.hud.show_result(_finished_run(stars), stars, 5, true, false, false)
	await wait_process_frames(2)
	assert_eq(game.hud._result._talk.words, "Biggest group: 5. I have drawn a small graph.")


## Shows the results of a try, and says what the big button does: its words, and where it leads.
func _main_button(dump: int, stars: Array[bool]) -> Array:
	_open_dump(dump)
	if stars[0] and dump != Dumps.SURPRISE:
		Settings.earn(dump, stars)
	game.hud.show_result(_finished_run(stars), stars, 5, stars[0] and Dumps.has_next(dump), false, false)
	var next: Button = game.hud.get_node("%Next")
	if not next.visible:
		return []
	for link: Dictionary in game.hud.next_pressed.get_connections() + game.hud.home_pressed.get_connections():
		link.signal.disconnect(link.callable)
	var led_to: Array[String] = []
	game.hud.next_pressed.connect(func() -> void: led_to.append("next"))
	game.hud.home_pressed.connect(func() -> void: led_to.append("home"))
	next.pressed.emit()
	return [next.text] + led_to


func test_the_first_win_of_a_dump_leads_home() -> void:
	var won: Array[bool] = [true, false, false]
	beat([0, 1, 2])
	assert_eq(_main_button(3, won), ["Take it home", "home"])
	assert_false((game.hud.get_node("%HomeAgain") as Button).visible, "one way home is enough")
	assert_eq(_main_button(3, won), ["Take it home", "home"], "the ship has not told its story yet")
	Settings.heard = ["first", "dump_1", "dump_2", "dump_3", "dump_4"]
	assert_eq(_main_button(3, won), ["Next pile", "next"], "a dump beaten before goes straight on")
	assert_true((game.hud.get_node("%HomeAgain") as Button).visible)
	beat(range(4, 11))
	assert_eq(_main_button(11, won), ["Take it home", "home"], "the last dump has no next one")
	assert_eq(_main_button(Dumps.SURPRISE, won), ["Next pile", "next"])
	assert_eq(_main_button(4, [false, false, false]), [], "a loss offers another go")
	Curtain.home = Curtain.TITLE
	assert_eq(_main_button(5, won), ["Next pile", "next"], "without the ship there is nothing to see")


## The next dump is chosen before the curtain has closed on the old one.
func test_back_while_leaving_gives_no_stars_to_the_next_dump() -> void:
	beat([0, 1, 2])
	_open_dump(3)
	game.run.core_out()
	game._show_result()
	press(game.hud, "%ReplayAgain")
	assert_eq(Settings.stars.keys(), [0, 1, 2, 3])
	assert_eq(caught(), Curtain.GAME)
	await wait_process_frames(2)
	game._play_next()
	assert_eq(Game.dump, 4)
	game.hud.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	game._go_home()
	game._replay()
	assert_eq(Settings.stars.keys(), [0, 1, 2, 3], "nobody has played the next one yet")
	assert_eq(caught(), Curtain.GAME)


func test_the_cards_wait_for_the_curtain_to_open() -> void:
	Curtain._running = Curtain.new()
	_open_dump(1)
	await wait_seconds(0.8)
	assert_eq((game.get_node("%Goals") as Control).modulate.a, 0.0)
	Curtain._running._is_blocking = false
	await wait_seconds(0.8)
	assert_eq((game.get_node("%Goals") as Control).modulate.a, 1.0)
	Curtain._running.free()


func test_nothing_comes_on_after_a_loss_a_surprise_or_without_the_ship() -> void:
	var won: Array[bool] = [true, false, false]
	var lost: Array[bool] = [false, false, false]
	_open_dump(3)
	assert_eq(game.hud._pick_line(_finished_run(lost), lost, 5, false, false).words,
		"The core is not lost. We know exactly where it is.")
	forget()
	_open_dump(Dumps.SURPRISE)
	assert_string_contains(game.hud._pick_line(_finished_run(won), won, 5, false, false).words, "Core recovered.")
	Curtain.home = Curtain.TITLE
	forget()
	_open_dump(3)
	Settings.earn(3, won)
	assert_string_contains(game.hud._pick_line(_finished_run(won), won, 5, false, false).words, "Core recovered.")


func test_the_results_know_about_a_flushed_toilet_and_someone_who_stayed() -> void:
	_open_dump(Dumps.SURPRISE)
	var won: Array[bool] = [true, false, false]
	assert_eq(game.hud._pick_line(_finished_run(won), won, 5, true, false).words,
		"Core safe. The toilet flushed itself. Very efficient.")
	var run := _finished_run(won)
	run.taps_left = 0
	Hud._results = 0
	assert_string_contains(game.hud._pick_line(run, won, 5, false, false).words, "phew")
	Hud._results = 0
	assert_string_contains(game.hud._pick_line(run, won, 5, false, true).words, "Core recovered.")


func test_nobody_talks_over_the_results_on_a_short_phone() -> void:
	_open_dump(Dumps.SURPRISE, 1600)
	var lost: Array[bool] = [false, false, false]
	game.hud.show_result(_finished_run(lost), lost, 5, true, false, false)
	await wait_process_frames(3)
	assert_false(game.hud._result._talk.visible)
