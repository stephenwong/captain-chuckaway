extends GutTest
## The menus: switches save, the picker picks the right dump, and the curtain swaps scenes once.

const _SETTINGS: PackedScene = preload("res://game/ui/menus/settings_panel.tscn")
const _HELP: PackedScene = preload("res://game/ui/menus/help_panel.tscn")
const _PICKER: PackedScene = preload("res://game/ui/menus/dump_picker.tscn")
## A small scene to change to, with nothing in it that needs the game.
const _SMALL_SCENE: String = "res://game/ui/menus/help_panel.tscn"


func before_all() -> void:
	Settings.path = "user://test-menus.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.music_on = true
	Settings.seen_help = false
	Settings.stars.clear()
	Settings.heard.clear()
	Engine.time_scale = 1.0


func _open(scene: PackedScene) -> PanelSheet:
	var panel: PanelSheet = scene.instantiate()
	add_child_autofree(panel)
	panel.open()
	return panel


func _press(button: BaseButton) -> void:
	if button.toggle_mode:
		button.button_pressed = not button.button_pressed
	button.pressed.emit()


func test_a_switch_saves_at_once() -> void:
	var panel: SettingsPanel = _open(_SETTINGS)
	_press(panel._toggles["music_on"])
	assert_false(Settings.music_on)
	Settings.music_on = true
	Settings.load_all()
	assert_false(Settings.music_on, "it was written to the file")


func test_switches_show_how_things_are_now() -> void:
	Settings.music_on = false
	var panel: SettingsPanel = _open(_SETTINGS)
	assert_false(panel._toggles["music_on"].button_pressed)
	assert_true(panel._toggles["sound_on"].button_pressed)


func test_stars_are_only_reset_after_asking() -> void:
	Settings.earn(2, [true, true, false])
	var panel: SettingsPanel = _open(_SETTINGS)
	_press(panel._reset)
	assert_true(panel._confirm.visible)
	assert_eq(Settings.star_count(), 2)
	panel._go_back()
	assert_false(panel._confirm.visible, "back only closes the question")
	assert_true(panel.is_open())
	Settings.seen_help = true
	Settings.hear("first")
	panel._reset_stars()
	assert_eq(Settings.star_count(), 0)
	assert_eq(Story.next_dump(), 0, "the next player starts from the beginning")
	assert_false(Settings.seen_help)
	assert_eq(Settings.heard.size(), 0, "the crew tell their story again")
	Settings.load_all()
	assert_eq(Settings.heard.size(), 0, "the saved file forgets it too")


func test_chats_can_be_reset_before_any_star_is_won() -> void:
	var panel: SettingsPanel = _open(_SETTINGS)
	assert_true(panel._reset.disabled, "there is nothing to reset")
	panel.close()
	Settings.hear("first")
	panel = _open(_SETTINGS)
	assert_false(panel._reset.disabled)
	_press(panel._reset)
	assert_eq(panel._question.text, "Forget the crew's chats?")
	panel._reset_stars()
	assert_eq(Settings.heard.size(), 0)
	assert_true(panel._reset.disabled)


func test_help_goes_through_every_step_then_closes() -> void:
	var panel: HelpPanel = _open(_HELP)
	watch_signals(panel)
	for step: int in 2:
		_press(panel._next)
	assert_signal_not_emitted(panel, "closed")
	assert_eq(panel._next.text, "Got it!")
	_press(panel._next)
	assert_signal_emit_count(panel, "closed", 1)
	assert_true(Settings.seen_help)


func test_pip_explains_each_step_once_she_has_her_portraits() -> void:
	var panel: HelpPanel = _open(_HELP)
	panel._has_pip = true
	for step: int in 3:
		panel._show_page(step)
		var line: Dictionary = CrewLines.hint("help_%d" % (step + 1))
		assert_eq([panel._talk.who, panel._talk.mood, panel._talk.words], [line.who, line.mood, line.words])
	panel._has_pip = false
	panel._show_page(2)
	assert_eq(panel._talk.who, &"captain", "he stands in for her")
	assert_string_contains(panel._talk.words, "that\ntoilet is mine")


func test_the_picker_reports_the_tile_that_was_pressed_once() -> void:
	for dump: int in 7:
		Settings.stars[dump] = [true, false, false]
	var panel: DumpPicker = _open(_PICKER)
	watch_signals(panel)
	assert_eq(panel._tiles.size(), Dumps.ALL.size() + 1)
	_press(panel._tiles[7])
	_press(panel._tiles[3])
	assert_signal_emit_count(panel, "picked", 1)
	assert_signal_emitted_with_parameters(panel, "picked", [7])


func test_dumps_still_to_come_are_locked() -> void:
	for beaten: int in [0, 2, 12]:
		for dump: int in beaten:
			Settings.stars[dump] = [true, false, false]
		var panel: DumpPicker = _open(_PICKER)
		for dump: int in panel._tiles:
			assert_eq(panel._tiles[dump].disabled, dump > beaten, "%s after %d" % [Dumps.named(dump), beaten])


func test_the_picker_offers_a_surprise() -> void:
	var panel: DumpPicker = _open(_PICKER)
	watch_signals(panel)
	_press(panel._tiles[Dumps.SURPRISE])
	assert_signal_emitted_with_parameters(panel, "picked", [Dumps.SURPRISE])


func test_the_bright_tile_is_the_dump_that_the_big_button_starts() -> void:
	for beaten: int in [0, 1, 12]:
		for dump: int in beaten:
			Settings.stars[dump] = [true, false, false]
		var panel: DumpPicker = _open(_PICKER)
		var bright: Array = panel._tiles.keys().filter(func(dump: int) -> bool: return panel._tiles[dump]._is_current)
		assert_eq(bright, [[0], [1], [Dumps.SURPRISE]][[0, 1, 12].find(beaten)])


func test_the_back_button_closes_an_open_menu_only() -> void:
	var panel: PanelSheet = _open(_HELP)
	watch_signals(panel)
	panel.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	panel.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_signal_emit_count(panel, "closed", 1)
	assert_false(panel.is_open())
	await wait_seconds(0.4)
	assert_false(panel.visible)


func test_a_menu_works_while_the_game_is_paused() -> void:
	var panel: PanelSheet = _open(_HELP)
	get_tree().paused = true
	panel.close()
	# This timer runs while the tree is paused.
	await get_tree().create_timer(0.4).timeout
	get_tree().paused = false
	assert_false(panel.visible)


func test_the_curtain_changes_the_scene_and_ignores_a_second_call() -> void:
	Engine.time_scale = 0.2
	get_tree().paused = true
	Curtain.go(_SMALL_SCENE)
	assert_eq(Engine.time_scale, 1.0)
	assert_true(Curtain.is_running())
	Curtain.go(Curtain.GAME)
	await wait_until(func() -> bool: return not Curtain.is_running(), 8.0)
	assert_false(Curtain.is_running())
	assert_false(get_tree().paused)
	var shown: Node = get_tree().current_scene
	assert_eq(shown.scene_file_path, _SMALL_SCENE)
	get_tree().current_scene = null
	shown.free()


func test_a_menu_closed_at_once_stays_closed() -> void:
	var panel: PanelSheet = _open(_SETTINGS)
	panel.close()
	await wait_seconds(0.5)
	assert_false(panel.visible)


func test_a_scene_that_cannot_load_leaves_the_old_one() -> void:
	var before: Node = get_tree().current_scene
	Curtain.go("res://no_such_scene.tscn")
	await wait_until(func() -> bool: return not Curtain.is_running(), 8.0)
	assert_eq(get_tree().current_scene, before)
	assert_engine_error_count(get_errors().size())


## They take their only picture in the first frame, so it would stay empty.
func test_the_curtain_never_holds_back_the_toys_in_the_menus() -> void:
	var scene := Node3D.new()
	add_child_autofree(scene)
	var menu := SubViewport.new()
	scene.add_child(menu)
	var toy := MeshInstance3D.new()
	menu.add_child(toy)
	var other := MeshInstance3D.new()
	scene.add_child(other)
	assert_eq(Curtain._hold_back(scene).values(), [[[other, 1]]])
	assert_eq([other.layers, toy.layers], [0, 1])


func test_the_curtain_fetches_what_the_ship_asks_for_later() -> void:
	var files: PackedStringArray = Curtain.files_for(Curtain.SHIP)
	assert_eq(files[0], Curtain.SHIP)
	for file: String in [
			"res://game/crew/captain.glb", "res://game/crew/pip.glb", "res://game/crew/clause.glb",
			"res://game/ship/pictures/bridge_0.webp", "res://game/ship/pictures/hull_1.webp"]:
		assert_has(files, file)
	assert_eq(Curtain.files_for(_SMALL_SCENE).size(), 1)


func test_everything_the_curtain_fetches_exists() -> void:
	for scene: String in Curtain._ALSO:
		for folder: String in Curtain._ALSO[scene]:
			assert_gt(ResourceLoader.list_directory("res://" + folder).size(), 0, folder)
		for file: String in Curtain.files_for(scene):
			assert_true(ResourceLoader.exists(file), file)


## Such a change works on the computer, but is lost when the game is packed for the phone.
func test_no_scene_changes_a_part_inside_a_copy_of_another_scene() -> void:
	for path: String in [Curtain.GAME, Curtain.TITLE, Curtain.SHIP]:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.begins_with("[node ") and " index=" in line:
				fail_test("%s: %s" % [path, line])
	pass_test("none found")
