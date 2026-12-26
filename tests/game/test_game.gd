extends GutTest
## Drives the real practice scene with touches and simulated play.

const SEED: int = 1101

var game: Game
var buzzes: Array[int]


func before_all() -> void:
	Settings.path = "user://test-settings.cfg"


func before_each() -> void:
	Game.pile_seed = SEED
	Game.with_treasure = false
	Settings.shake_on = true
	Settings.vibration_on = true
	buzzes = []
	_start_game()


func after_each() -> void:
	Engine.time_scale = 1.0
	Curtain.home = Curtain.SHIP


func after_all() -> void:
	Game.pile_seed = 0
	Game.with_treasure = true
	Settings.shake_on = true
	Settings.vibration_on = true


func test_a_tap_uses_exactly_one_tap_even_when_repeated() -> void:
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.TAPS)
	var before: int = game.pile.pieces().size()
	var group: Array = game.groups[0]
	game.tap(group)
	game.tap(group)
	game.tap(game.groups[-1])
	await _wait_for_turn()
	assert_eq(game.run.taps_left, Game.TAPS - 1)
	assert_lte(game.pile.pieces().size(), before - group.size())


func test_a_finger_lights_a_group_and_lifting_implodes_it() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(at, true)
	assert_gt(_count(JunkBody.Look.CHOSEN), 2)
	assert_eq(game.state, Game.State.READY, "nothing goes off until the finger lifts")
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)
	assert_eq(game.run.taps_left, Game.TAPS - 1)


func test_pressing_a_group_points_an_arrow_the_way_the_core_is_pulled() -> void:
	await _wait_for_turn()
	var arrow: PullArrow = game.get_node("%PullArrow")
	assert_false(arrow.visible)
	var shown: int = 0
	for group: Array in game.groups:
		game._press(group)
		var pull: Vector3 = Pull.on_core(game.pile.core.position, game.pile.places(group))
		assert_eq(arrow.visible, not pull.is_zero_approx())
		if arrow.visible:
			shown += 1
			assert_almost_eq(arrow.basis.y.normalized(), pull.normalized(), Vector3.ONE * 0.01)
	assert_gt(shown, 0)
	game._press([])
	assert_false(arrow.visible, "sliding away hides it")


func test_a_core_stuck_for_two_turns_gets_a_free_rescue() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	var types: Array[JunkType] = JunkType.load_all()
	# Mixed junk over the hatch, and a ready group high above that cannot help.
	for i: int in 4:
		_add_frozen(types[i], Vector3(-0.4 + 0.8 * (i % 2), 0.5, -0.4 + 0.8 * floorf(i / 2.0)))
	for i: int in 3:
		_add_frozen(types[4], Vector3(-1.4 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(1.4, 1.2, 0)
	game._settle()
	await _wait_for_turn()
	assert_eq(game.groups.size(), 1, "one stuck turn is not enough")
	game._settle()
	await _wait_for_turn()
	assert_eq(game.groups.size(), 2)
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.TAPS, "a rescue is free")
	assert_eq((game.get_node("%BannerTitle") as Label).text, "Need a hand?")
	assert_string_contains((game.get_node("%BannerReason") as Label).text, "Tap the flashing")
	assert_true(game.groups.any(func(group: Array) -> bool:
		return Rescue.helps(game.pile.core.position, game.pile.places(group))))


func test_a_chain_says_what_came_together() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	game.pile.core.freeze = true
	game._waiting.clear()
	for i: int in 5:
		_add_frozen(load("res://game/junk/ball.tres"), Vector3(-1.4 + i * 0.7, 3.0, 0))
	for i: int in 4:
		_add_frozen(load("res://game/junk/crate.tres"), Vector3(-1.4 + i * 0.7, 1.2, 0))
	game.run.tap()
	game._resolve(0.0)
	assert_eq(game.run.chain, 2, "new matches must go off by themselves")
	await wait_physics_frames(15)
	assert_eq((game.get_node("%BannerTitle") as Label).text, "x2")
	assert_eq((game.get_node("%BannerReason") as Label).text, "5 helmets came together!")
	assert_almost_eq((game.get_node("%Banner") as Control).modulate.a, 1.0, 0.01)


func test_rescues_stop_after_three_tries() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	var ball: JunkType = load("res://game/junk/ball.tres")
	var crate: JunkType = load("res://game/junk/crate.tres")
	# Pieces that change are moved far apart, so no rescue can ever work.
	var moved: Array[int] = [0]
	game.pile.child_entered_tree.connect(func(body: JunkBody) -> void:
		body.freeze = true
		moved[0] += 1
		body.position = Vector3(50.0 * moved[0], 0, 0))
	# Five sets over the hatch, too far apart to touch: a crate and two balls in each.
	for height: int in 5:
		for piece: Array in [[crate, Vector3.ZERO], [ball, Vector3(-0.8, 0, 0)], [ball, Vector3(0, 0, 0.8)]]:
			_add_still(piece[0], piece[1] + Vector3(0, 1.0 - height * 2.0, 0))
	for i: int in 3:
		_add_still(ball, Vector3(-1.4 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(0, 1.2, 0)
	for turn: int in Rescue.STUCK_TURNS:
		game._settle()
		await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_eq(game._rescues, Rescue.MAX_TRIES)
	assert_eq((game.get_node("%BannerTitle") as Label).text, "", "a failed rescue promises nothing")


func test_a_rescued_match_flashes_until_a_tap() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	# One group over the hatch, and another high above that cannot help.
	for i: int in 3:
		_add_frozen(load("res://game/junk/ball.tres"), Vector3(-0.7 + i * 0.7, 0.5, 0))
		_add_frozen(load("res://game/junk/crate.tres"), Vector3(-0.7 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(0, 1.3, 0)
	await wait_physics_frames(2)
	game._find_groups()
	game._is_rescuing = true
	game._show_rescue()
	var banner: Control = game.get_node("%Banner")
	var flashing: Array = game.pile.pieces().filter(func(body: JunkBody) -> bool: return body._flash != null)
	assert_eq(flashing.size(), 3)
	var body: JunkBody = flashing[0]
	var mesh: MeshInstance3D = body.model.get_child(0)
	await wait_seconds(0.1)
	assert_gt(body.model.scale.x, 1.05)
	assert_eq(banner.modulate.a, 1.0)
	var others: Array = game.groups.filter(func(group: Array) -> bool: return body.id not in group)
	game._press(others[0])
	assert_not_null(mesh.material_overlay, "pressing another group must not stop it")
	assert_true(body._flash.is_valid())
	game.tap(others[0])
	assert_eq(banner.modulate.a, 0.0, "a tap clears the message")
	assert_null(mesh.material_overlay)
	await wait_seconds(0.1)
	assert_eq(body.model.scale, Vector3.ONE, "a tap stops the flash")
	body.flash()
	body.swell(0.1)
	assert_false(body._flash.is_valid(), "going off must stop the flash")


func test_a_rescue_that_makes_no_match_tries_again() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	var ball: JunkType = load("res://game/junk/ball.tres")
	var crate: JunkType = load("res://game/junk/crate.tres")
	var sofa: JunkType = load("res://game/junk/sofa.tres")
	# Hold changed pieces still too, so they cannot roll back together.
	game.pile.child_entered_tree.connect(func(body: JunkBody) -> void: body.freeze = true)
	# Two sofas reach the ball, but once they turn into balls they no longer touch it.
	_add_frozen(ball, Vector3(0, 0.3, 0))
	_add_frozen(sofa, Vector3(-1.09, 0.3, 0))
	_add_frozen(sofa, Vector3(0, 0.3, 1.09), PI / 2.0)
	# These still touch after the change.
	_add_frozen(crate, Vector3(0, 1.4, 0))
	_add_frozen(ball, Vector3(-0.8, 1.4, 0))
	_add_frozen(ball, Vector3(0, 1.4, 0.8))
	# A ready group that cannot help, so the pile is not shaken.
	for i: int in 3:
		_add_frozen(sofa, Vector3(-1.4 + i * 0.7, 4.5, 0))
	game.pile.core.freeze = true
	game.pile.core.position = Vector3(1.4, 1.2, 0)
	for turn: int in Rescue.STUCK_TURNS:
		assert_eq(_count_kind(ball), 3, "no rescue yet")
		game._settle()
		await _wait_for_turn()
	assert_eq(_count_kind(sofa), 3, "the first try changed the two low sofas")
	assert_true(game.groups.any(func(group: Array) -> bool:
		return Rescue.helps(game.pile.core.position, game.pile.places(group))))
	assert_eq(game.run.taps_left, Game.TAPS)


func test_a_drag_turns_the_view_and_never_taps() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	var view: Transform3D = game.camera.transform
	_touch(at, true)
	_drag(at, Vector2(20, 0))
	assert_eq(game.camera.transform, view, "a small slip is still a tap")
	_drag(at, Vector2(20, 0))
	assert_ne(game.camera.transform, view)
	assert_eq(_count(JunkBody.Look.CHOSEN), 0)
	_touch(at, false)
	assert_eq(game.state, Game.State.READY)
	assert_eq(game.run.taps_left, Game.TAPS)


func test_a_second_finger_is_ignored() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(Vector2(5, 900), true)
	_touch(at, true, 1)
	_touch(at, false, 1)
	assert_eq(game.run.taps_left, Game.TAPS)
	_touch(Vector2(5, 900), false)
	assert_eq(game.run.taps_left, Game.TAPS)


func test_tapping_dull_junk_explains_and_costs_nothing() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(false)
	_touch(at, true)
	_touch(at, false)
	assert_eq(game.run.taps_left, Game.TAPS)
	assert_string_contains((game.get_node("%Message") as Label).text, "You need 3 touching!")


func test_the_open_menu_blocks_taps() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	(game.get_node("%OpenMenu") as Button).pressed.emit()
	await wait_process_frames(2)
	var event := InputEventScreenTouch.new()
	event.position = at
	for is_down: bool in [true, false]:
		event = event.duplicate()
		event.pressed = is_down
		get_viewport().push_input(event)
	assert_eq(game.run.taps_left, Game.TAPS)


func test_the_open_menu_stops_the_game_until_it_closes() -> void:
	await _wait_for_turn()
	(game.get_node("%OpenMenu") as Button).pressed.emit()
	assert_true(get_tree().paused)
	(game.get_node("%CloseMenu") as Button).pressed.emit()
	assert_false(get_tree().paused)
	(game.get_node("%OpenMenu") as Button).pressed.emit()
	game.free()
	assert_false(get_tree().paused, "leaving must not freeze the next screen")


func test_a_finger_already_down_when_the_pile_settles_still_counts() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	game.state = Game.State.SETTLING
	_touch(at, true)
	assert_eq(_count(JunkBody.Look.CHOSEN), 0)
	game._next_turn(0.0)
	assert_gt(_count(JunkBody.Look.CHOSEN), 2)
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)


func test_a_trembling_finger_does_not_cancel_a_tap() -> void:
	await _wait_for_turn()
	var at: Vector2 = _find_on_screen(true)
	_touch(at, true)
	for tremor: int in 30:
		_drag(at, Vector2(2.0 if tremor % 2 == 0 else -2.0, 0))
	_touch(at, false)
	assert_eq(game.state, Game.State.IMPLODING)


func test_going_home_keeps_the_stars_won_so_far() -> void:
	Settings.stars.clear()
	Settings.heard.clear()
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
	Game.dump = Dumps.SURPRISE
	Settings.stars.clear()
	Settings.heard.clear()


## Where the curtain is taking the player. It stops before the scene changes, which would take the tests with it.
func _caught() -> String:
	if not Curtain.is_running():
		return ""
	Curtain._running.queue_free()
	return Curtain._running._scene


func test_home_is_the_ship_from_the_menu_and_the_results() -> void:
	for button: String in ["%Home", "%HomeAgain"]:
		(game.get_node(button) as Button).pressed.emit()
		assert_eq(_caught(), Curtain.SHIP)
	Curtain.home = Curtain.TITLE
	(game.get_node("%HomeAgain") as Button).pressed.emit()
	assert_eq(_caught(), Curtain.TITLE)


func test_next_goes_straight_on_without_the_ship() -> void:
	_beat(range(4))
	Game.dump = 3
	(game.get_node("%Next") as Button).pressed.emit()
	assert_eq(Game.dump, 4)
	assert_eq(_caught(), Curtain.GAME)
	Game.choose(Dumps.SURPRISE)
	(game.get_node("%Next") as Button).pressed.emit()
	assert_eq(Game.dump, Dumps.SURPRISE)
	assert_eq(_caught(), Curtain.GAME)
	Settings.stars.clear()


# What the crew say.

## Starts a dump on a phone of this height, for someone who has played before.
func _open_dump(dump: int, tall: int = 2400) -> void:
	game.free()
	Settings.seen_help = true
	Game.choose(dump)
	var phone := SubViewport.new()
	phone.size = Vector2i(1080, tall)
	phone.own_world_3d = true
	add_child_autofree(phone)
	game = (load(Curtain.GAME) as PackedScene).instantiate()
	phone.add_child(game)


func _beat(dumps: Array) -> void:
	for dump: int in dumps:
		Settings.stars[dump] = [true, false, false]


func _forget() -> void:
	Settings.seen_help = false
	Settings.stars.clear()
	Settings.heard.clear()
	Game.choose(Dumps.SURPRISE)
	Hud._results = 0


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
	_forget()


func test_the_captain_stops_by_himself() -> void:
	_open_dump(1)
	await wait_seconds(4.5)
	assert_false(game.hud._intro.visible)
	_forget()


func test_the_introduction_never_covers_the_name_of_the_dump() -> void:
	for tall: int in [1920, 2400]:
		_open_dump(11, tall)
		await wait_seconds(1.6)
		var place: Rect2 = game.hud._intro.get_global_rect()
		assert_lt(place.end.y, (game.get_node("%DumpTitle") as Control).get_global_rect().position.y)
		assert_true(Rect2(0, 0, 1080, tall).encloses(place))
	_forget()


func test_the_captain_waits_for_the_curtain_to_open() -> void:
	Curtain._running = Curtain.new()
	_open_dump(1)
	assert_false(game.hud._intro.visible)
	Curtain._running._is_blocking = false
	await wait_process_frames(3)
	assert_true(game.hud._intro.visible)
	Curtain._running.free()
	_forget()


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
	_forget()


func _finished_run(stars: Array[bool]) -> LevelRun:
	var run := LevelRun.new(10, 1, true)
	run.tap()
	if stars[0]:
		run.core_out()
	if stars[2]:
		run.treasure_out()
	return run


func test_the_results_say_what_the_new_core_switched_on() -> void:
	_forget()
	_beat([0, 5])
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
	_forget()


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
	_forget()
	var won: Array[bool] = [true, false, false]
	_beat([0, 1, 2])
	assert_eq(_main_button(3, won), ["Take it home", "home"])
	assert_false((game.hud.get_node("%HomeAgain") as Button).visible, "one way home is enough")
	assert_eq(_main_button(3, won), ["Take it home", "home"], "the ship has not told its story yet")
	Settings.heard = ["first", "dump_1", "dump_2", "dump_3", "dump_4"]
	assert_eq(_main_button(3, won), ["Next pile", "next"], "a dump beaten before goes straight on")
	assert_true((game.hud.get_node("%HomeAgain") as Button).visible)
	_beat(range(4, 11))
	assert_eq(_main_button(11, won), ["Take it home", "home"], "the last dump has no next one")
	assert_eq(_main_button(Dumps.SURPRISE, won), ["Next pile", "next"])
	assert_eq(_main_button(4, [false, false, false]), [], "a loss offers another go")
	Curtain.home = Curtain.TITLE
	assert_eq(_main_button(5, won), ["Next pile", "next"], "without the ship there is nothing to see")
	_forget()


## The next dump is chosen before the curtain has closed on the old one.
func test_back_while_leaving_gives_no_stars_to_the_next_dump() -> void:
	_forget()
	_beat([0, 1, 2])
	_open_dump(3)
	game.run.core_out()
	game._show_result()
	(game.hud.get_node("%ReplayAgain") as Button).pressed.emit()
	assert_eq(Settings.stars.keys(), [0, 1, 2, 3])
	assert_eq(_caught(), Curtain.GAME)
	await wait_process_frames(2)
	game._play_next()
	assert_eq(Game.dump, 4)
	game.hud.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	game._go_home()
	game._replay()
	assert_eq(Settings.stars.keys(), [0, 1, 2, 3], "nobody has played the next one yet")
	assert_eq(_caught(), Curtain.GAME)
	_forget()


func test_the_cards_wait_for_the_curtain_to_open() -> void:
	Curtain._running = Curtain.new()
	_open_dump(1)
	await wait_seconds(0.8)
	assert_eq((game.get_node("%Goals") as Control).modulate.a, 0.0)
	Curtain._running._is_blocking = false
	await wait_seconds(0.8)
	assert_eq((game.get_node("%Goals") as Control).modulate.a, 1.0)
	Curtain._running.free()
	_forget()


func test_nothing_comes_on_after_a_loss_a_surprise_or_without_the_ship() -> void:
	_forget()
	var won: Array[bool] = [true, false, false]
	var lost: Array[bool] = [false, false, false]
	_open_dump(3)
	assert_eq(game.hud._pick_line(_finished_run(lost), lost, 5, false, false).words,
		"The core is not lost. We know exactly where it is.")
	_forget()
	_open_dump(Dumps.SURPRISE)
	assert_string_contains(game.hud._pick_line(_finished_run(won), won, 5, false, false).words, "Core recovered.")
	Curtain.home = Curtain.TITLE
	_forget()
	_open_dump(3)
	Settings.earn(3, won)
	assert_string_contains(game.hud._pick_line(_finished_run(won), won, 5, false, false).words, "Core recovered.")
	_forget()


func test_the_results_know_about_a_flushed_toilet_and_someone_who_stayed() -> void:
	_forget()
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
	_forget()


func test_nobody_talks_over_the_results_on_a_short_phone() -> void:
	_open_dump(Dumps.SURPRISE, 1600)
	var lost: Array[bool] = [false, false, false]
	game.hud.show_result(_finished_run(lost), lost, 5, true, false, false)
	await wait_process_frames(3)
	assert_false(game.hud._result._talk.visible)
	_forget()


func test_random_play_always_finishes() -> void:
	for number: int in 4:
		if number > 0:
			game.free()
			Game.pile_seed = SEED + number
			_start_game()
		seed(number)
		await _play_until_over()
		assert_eq(game.state, Game.State.OVER)
		assert_true(game.run.is_over())
		assert_between(game.run.taps_left, 0, Game.TAPS)


func test_shakes_stop_after_three_in_a_row() -> void:
	await _wait_for_turn()
	# Two pieces can never make a group, so no shake can help.
	for body: JunkBody in game.pile.pieces().slice(2):
		body.free()
	game.pile.core.freeze = true
	game._settle()
	await _wait_for_turn()
	assert_eq(game.state, Game.State.OVER)
	assert_false(game.run.won)
	assert_eq(buzzes.count(120), LevelRun.MAX_SHAKES)


func test_the_last_resort_makes_a_match() -> void:
	await _wait_for_turn()
	var types: Array[JunkType] = JunkType.load_all()
	for body: JunkBody in game.pile.pieces():
		body.free()
	for i: int in 5:
		game.pile.add(types[i], Transform3D(Basis.IDENTITY, Vector3(i % 2 * 0.9, 1.0 + i * 0.8, 0)))
	game.pile.core.freeze = true
	game._settle()
	for frame: int in 1200:
		await wait_physics_frames(1)
		if game.pile.kinds().values().count(game.pile.kinds().values()[0]) == 5:
			break
	assert_eq(game.pile.kinds().values().count(game.pile.kinds().values()[0]), 5)


func test_a_core_falling_after_the_last_tap_still_wins() -> void:
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	game.run.taps_left = 0
	game.pile.core.position = Vector3(0, 20, 0)
	game.pile.core.gravity_scale = 0.12
	game.pile.core.linear_velocity = Vector3(0, -3, 0)
	game._settle()
	await wait_physics_frames(155)
	assert_eq(game.state, Game.State.LAST_FALL, "it must wait for the falling core")
	await _wait_for_turn()
	assert_true(game.run.won)


func test_a_core_that_never_lands_loses_after_the_last_tap() -> void:
	Engine.time_scale = 4.0
	await _wait_for_turn()
	for body: JunkBody in game.pile.pieces():
		body.free()
	game.run.taps_left = 0
	game.pile.core.position = Vector3(0, 100, 0)
	game.pile.core.gravity_scale = 0.0
	game.pile.core.linear_velocity = Vector3(0, -1, 0)
	game._settle()
	await _wait_for_turn()
	assert_eq(game.state, Game.State.OVER)
	assert_false(game.run.won)


func test_the_core_leaving_lets_the_turn_finish_then_wins() -> void:
	await _wait_for_turn()
	var before: int = game.pile.pieces().size()
	game.tap(game.groups[0])
	_drop_core()
	await wait_physics_frames(3)
	assert_true(game.run.won)
	assert_eq(game.state, Game.State.IMPLODING)
	await _wait_for_turn()
	assert_eq(game.state, Game.State.OVER)
	assert_lt(game.pile.pieces().size(), before)
	await wait_for_signal(game.get_node("%Finale").finished, 5.0)
	assert_true((game.get_node("%Result") as Control).visible)
	assert_eq((game.get_node("%ResultTitle") as Label).text, "Core out!")


func test_a_core_rolling_out_between_taps_hides_the_arrow_and_offers_to_stay() -> void:
	await _start_with_treasure()
	for group: Array in game.groups:
		game._press(group)
		if game._arrow.visible:
			break
	assert_true(game._arrow.visible)
	_drop_core()
	await wait_physics_frames(3)
	assert_eq(game.state, Game.State.SETTLING)
	assert_false(game._arrow.visible)
	assert_false(game._treasure_arrow.visible)
	assert_false(_is_shown("%Leave"), "only once the pile has settled")
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_true(_is_shown("%Leave"))
	assert_eq((game.get_node("%BannerReason") as Label).text, "Keep tapping, or leave now")


func test_leaving_wins_at_the_hatch_without_the_treasure() -> void:
	await _start_with_treasure()
	_drop_core()
	await wait_physics_frames(3)
	await _wait_for_turn()
	(game.get_node("%Leave") as Button).pressed.emit()
	assert_eq(game.state, Game.State.OVER)
	await wait_seconds(0.6)
	var blast: Node3D = game.effects.get_child(-1)
	assert_almost_eq(blast.global_position, Finale._HATCH, Vector3.ONE * 0.01)
	await wait_for_signal(game.get_node("%Finale").finished, 5.0)
	assert_almost_eq(game.pile.treasure.position.y, Finale._LEFT_BEHIND.y, 0.05, "it drops to the floor")
	assert_true(game.run.won)
	assert_false(game.run.treasure_saved)


func test_turns_still_settle_early_after_the_core_has_left() -> void:
	await _start_with_treasure()
	_drop_core()
	await wait_physics_frames(3)
	await _wait_for_turn()
	# A quick turn can be ready just before the core has dropped clear of the floor.
	await wait_physics_frames(30)
	assert_true(game.pile.core.freeze, "parked below the floor")
	assert_false(game.pile.core.visible)
	assert_gt(game.pile.core.position.y, -3.0, "it must not fall for ever")
	assert_true(game.pile.core.is_still(), "it no longer holds up a turn")
	assert_does_not_have(game.pile.balls(), game.pile.core)
	assert_eq(game.left, ["core"] as Array[String], "counted once")


func test_the_beam_saves_the_toilet_and_play_goes_on_for_the_core() -> void:
	await _start_with_treasure()
	game.pile.treasure.position = game.pile.beam.position * Vector3(0.7, 1, 1)
	await wait_physics_frames(3)
	assert_true(game.run.treasure_saved)
	assert_false(game.run.won)
	await _wait_for_turn()
	assert_eq(game.state, Game.State.READY)
	assert_false(_is_shown("%Leave"), "the core is still inside")
	await wait_seconds(0.8)
	assert_false(game.pile.treasure.visible)
	assert_eq(game.left, ["treasure"] as Array[String])


func test_the_core_hatch_flushes_the_toilet_and_the_core_can_still_win() -> void:
	await _start_with_treasure()
	for body: JunkBody in game.pile.pieces().slice(12):
		body.free()
	game.pile.treasure.position = Vector3(0, -0.2, 0)
	await wait_physics_frames(3)
	assert_false(game.run.treasure_saved)
	assert_eq((game.get_node("%BannerTitle") as Label).text, "Toilet flushed!")
	_drop_core()
	await _wait_for_turn()
	assert_eq(game.left, ["flushed", "core"] as Array[String])
	assert_true(game.run.won)
	assert_eq(game.state, Game.State.OVER, "there is nothing to stay for")
	assert_false(game.run.treasure_saved)


func test_the_toilet_is_pulled_sideways_twice_as_hard_and_its_arrow_agrees() -> void:
	await _start_with_treasure()
	var toilet: Treasure = game.pile.treasure
	var shown: int = 0
	for group: Array in game.groups:
		var places: Array[Vector3] = game.pile.places(group)
		var usual: Vector3 = Pull.on_core(toilet.position, places)
		var pull: Vector3 = toilet.pull_from(places)
		assert_almost_eq(pull, usual * Vector3(2, 1, 2), Vector3.ONE * 0.001)
		game._press(group)
		if game._treasure_arrow.visible:
			shown += 1
			assert_almost_eq(game._treasure_arrow.basis.y.normalized(), pull.normalized(), Vector3.ONE * 0.01)
	assert_gt(shown, 0)


func test_the_pod_starts_in_view_and_in_front_on_either_side() -> void:
	var sides: Array[float] = []
	for number: int in 8:
		game.free()
		Game.pile_seed = SEED + number
		Game.with_treasure = true
		_start_game()
		var pod: Vector3 = game.pile.beam.pod_place()
		sides.append(signf(pod.x))
		var at: Vector2 = game.camera.unproject_position(pod)
		assert_between(at.x, 0.0, get_viewport().get_visible_rect().size.x)
		assert_lt(pod.distance_to(game.camera.position), Vector3(0, pod.y, 0).distance_to(game.camera.position))
	assert_has(sides, -1.0)
	assert_has(sides, 1.0)


func test_the_pod_leaves_once_the_toilet_is_gone() -> void:
	await _start_with_treasure()
	var beam: RescueBeam = game.pile.beam
	assert_true(beam.visible)
	game.pile.treasure.position = Vector3(0, -0.2, 0)
	await wait_physics_frames(3)
	# The light goes out with the next drawn frame, which can lag behind on a busy PC.
	await wait_process_frames(3)
	assert_false(beam._light.visible, "a flushed toilet cannot be beamed up")
	await wait_seconds(1.2)
	assert_false(beam.visible)


func test_the_core_cannot_use_the_beam() -> void:
	await _start_with_treasure()
	game.pile.core.position = game.pile.beam.position * Vector3(0.7, 1, 1)
	await wait_physics_frames(3)
	assert_eq(game.left, [] as Array[String])


func test_random_play_with_a_treasure_always_finishes() -> void:
	for number: int in 4:
		game.free()
		Game.pile_seed = SEED + number
		Game.with_treasure = true
		_start_game()
		seed(number)
		await _play_until_over()
		assert_eq(game.state, Game.State.OVER)


func test_a_quick_second_chain_marker_stays_bright() -> void:
	var marker: Control = game.get_node("%Banner")
	game.hud.show_chain(2, "")
	await wait_seconds(1.0)
	game.hud.show_chain(3, "")
	await wait_seconds(1.0)
	assert_almost_eq(marker.modulate.a, 1.0, 0.01)
	await wait_seconds(1.0)
	assert_almost_eq(marker.modulate.a, 0.0, 0.01)


func test_switches_stop_shake_and_vibration() -> void:
	Settings.shake_on = false
	Settings.vibration_on = false
	game.effects.implosion_finished(5, 3)
	game.effects.pile_shaken()
	await wait_process_frames(2)
	assert_eq(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)
	assert_eq(buzzes, [] as Array[int])
	Settings.shake_on = true
	Settings.vibration_on = true
	game.effects.implosion_finished(5, 3)
	await wait_process_frames(2)
	assert_ne(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)
	assert_eq(buzzes.size(), 1)


func test_effects_clean_up_after_themselves() -> void:
	var before: int = game.effects.get_child_count()
	game.effects.blast(Vector3.UP, Color.RED, 5)
	assert_gt(game.effects.get_child_count(), before)
	await wait_seconds(1.5)
	assert_eq(game.effects.get_child_count(), before)


func test_the_rest_of_the_pile_steps_back_while_a_group_is_held() -> void:
	await _start_game()
	await _wait_for_turn()
	var paint: ShaderMaterial = load("res://game/junk/look/toy.tres")
	assert_eq(float(paint.get_shader_parameter(&"hush")), 0.0)
	game._press(game.groups[0])
	await wait_seconds(0.3)
	assert_almost_eq(float(paint.get_shader_parameter(&"hush")), 1.0, 0.001)
	game._press([])
	await wait_seconds(0.4)
	assert_almost_eq(float(paint.get_shader_parameter(&"hush")), 0.0, 0.001)


func _start_game() -> void:
	game = (load("res://game/play/game.tscn") as PackedScene).instantiate()
	add_child_autofree(game)
	game.effects.vibrate = func(milliseconds: int) -> void: buzzes.append(milliseconds)


func _start_with_treasure() -> void:
	game.free()
	Game.with_treasure = true
	_start_game()
	await _wait_for_turn()


func _is_shown(path: String) -> bool:
	return (game.get_node(path) as Control).visible


func _wait_for_turn() -> void:
	for frame: int in 2400:
		if game.state in [Game.State.READY, Game.State.OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func _play_until_over() -> void:
	for turn: int in Game.TAPS + 1:
		Engine.time_scale = 4.0
		await _wait_for_turn()
		if game.state == Game.State.OVER:
			return
		game.tap(game.groups.pick_random())


func _add_frozen(type: JunkType, at: Vector3, turn: float = 0.0) -> void:
	game.pile.add(type, Transform3D(Basis(Vector3.UP, turn), at)).freeze = true


## Adds a piece that stays put even when the test moves new pieces away.
func _add_still(type: JunkType, at: Vector3) -> void:
	var body: JunkBody = game.pile.add(type, Transform3D.IDENTITY)
	body.freeze = true
	body.position = at


func _count_kind(type: JunkType) -> int:
	return game.pile.pieces().filter(func(body: JunkBody) -> bool: return body.type == type).size()


func _drop_core() -> void:
	game.pile.core.position = Vector3(0, -0.2, 0)
	game.pile.core.reset_physics_interpolation()


## A screen position where a tappable, or a dull, piece is in front.
func _find_on_screen(tappable: bool) -> Vector2:
	for body: JunkBody in game.pile.pieces():
		var at: Vector2 = game.camera.unproject_position(body.global_position)
		var front: JunkBody = game.camera.piece_at(at)
		if front != null and (front.look == JunkBody.Look.READY) == tappable:
			return at
	fail_test("no such piece in view")
	return Vector2.ZERO


func _count(look: JunkBody.Look) -> int:
	return game.pile.pieces().filter(func(body: JunkBody) -> bool: return body.look == look).size()


func _touch(at: Vector2, is_down: bool, finger: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = is_down
	event.index = finger
	game.camera._unhandled_input(event)


func _drag(at: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at + by
	event.relative = by
	game.camera._unhandled_input(event)
