extends GutTest
## The title screen: its layout and its panels.


func before_all() -> void:
	Settings.path = "user://test-settings.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.seen_help = false
	Settings.dump = 0
	Settings.stars.clear()


func _open_title(size: Vector2i) -> Title:
	var phone := SubViewport.new()
	phone.size = size
	phone.own_world_3d = true
	add_child_autofree(phone)
	var title: Title = (load(Curtain.TITLE) as PackedScene).instantiate()
	phone.add_child(title)
	return title


func test_everything_fits_on_short_and_tall_phones() -> void:
	for size: Vector2i in [Vector2i(1080, 1920), Vector2i(1080, 2340), Vector2i(1080, 2400)]:
		var title: Title = _open_title(size)
		await wait_process_frames(3)
		var screen := Rect2(Vector2.ZERO, size)
		for button: String in ["%Play", "%Dumps", "%Surprise", "%Help", "%Settings"]:
			assert_true(screen.encloses((title.get_node(button) as Control).get_global_rect()), button)


func test_the_first_play_explains_the_game() -> void:
	var title: Title = _open_title(Vector2i(1080, 2340))
	await wait_process_frames(2)
	(title.get_node("%Play") as Button).pressed.emit()
	assert_true((title.get_node("%HelpPanel") as Control).visible)


func test_back_closes_a_panel() -> void:
	var title: Title = _open_title(Vector2i(1080, 2340))
	await wait_process_frames(2)
	(title.get_node("%Settings") as Button).pressed.emit()
	var closed: Array[bool] = []
	title.get_node("%SettingsPanel").connect(&"closed", func() -> void: closed.append(true))
	title.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(closed.size(), 1)


func test_the_dump_to_continue_is_named_once_there_is_progress() -> void:
	var title: Title = _open_title(Vector2i(1080, 2340))
	assert_false((title.get_node("%Next") as Control).visible)
	Settings.dump = 2
	Settings.save()
	title = _open_title(Vector2i(1080, 2340))
	assert_eq((title.get_node("%Next") as Label).text, "Dump 3: Throne Room")
	assert_true((title.get_node("%Next") as Control).visible)


func test_the_core_can_be_poked_but_not_through_a_panel() -> void:
	var title: Title = _open_title(Vector2i(1080, 2340))
	await wait_seconds(1.5)
	var toys: ToyDrift = title.get_node("%Toys")
	watch_signals(toys)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = (title.get_node("%Camera") as Camera3D).unproject_position(toys.global_position)
	title.get_viewport().push_input(touch)
	assert_signal_emit_count(toys, "poked", 1)
	(title.get_node("%Help") as Button).pressed.emit()
	title.get_viewport().push_input(touch)
	assert_signal_emit_count(toys, "poked", 1)


## Without this, a second tap on Home locked the title for good.
func test_play_still_works_after_a_tap_while_the_curtain_opens() -> void:
	Settings.seen_help = true
	var title: Title = _open_title(Vector2i(1080, 2340))
	Curtain._running = Curtain.new()
	(title.get_node("%Play") as Button).pressed.emit()
	assert_false(title._is_leaving)
	Curtain._running.free()


func test_the_captain_tells_the_story() -> void:
	var title: Title = _open_title(Vector2i(1080, 2340))
	await wait_process_frames(3)
	var captain: CaptainTalk = title.get_node("%Captain")
	assert_string_contains(captain.words, "glowing cores")
	assert_lt(title._logo_home.y, 6.0)
	assert_true(Rect2(0, 0, 1080, 2340).encloses(captain._bubble.get_global_rect()))
