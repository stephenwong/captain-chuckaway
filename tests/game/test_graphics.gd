extends GutTest
## The three graphics levels: what each one changes, where it shows, and what it must never touch.

const _SCREENS: Array[String] = [Curtain.TITLE, Curtain.SHIP, Curtain.GAME]
const _SETTINGS: PackedScene = preload("res://game/ui/menus/settings_panel.tscn")
const _LOW: Graphics.Level = Graphics.Level.LOW
const _MEDIUM: Graphics.Level = Graphics.Level.MEDIUM
const _HIGH: Graphics.Level = Graphics.Level.HIGH


func before_all() -> void:
	Settings.path = "user://test-graphics.cfg"


func before_each() -> void:
	Settings.seen_help = true
	Settings.heard = ["first"]
	Game.pile_seed = 1101


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.seen_help = false
	Settings.heard.clear()
	Settings.graphics = _HIGH
	Graphics.apply(get_tree())
	Game.pile_seed = 0


func test_high_is_the_full_look_and_the_one_to_start_with() -> void:
	assert_eq(Settings.graphics, _HIGH)
	assert_eq(Graphics.LOOKS[_HIGH], {
		"scale": 1.0, "smoothing": Viewport.MSAA_4X, "glow": true, "ripples": true, "sparks": 1.0,
		"shadow_size": 4096, "shadow_edges": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	})
	assert_eq(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d"), Viewport.MSAA_4X)


func test_each_level_is_lighter_than_the_one_above() -> void:
	for pair: Array in [[_LOW, _MEDIUM], [_MEDIUM, _HIGH]]:
		for part: String in ["scale", "smoothing", "sparks", "shadow_size"]:
			assert_lt(Graphics.LOOKS[pair[0]][part], Graphics.LOOKS[pair[1]][part], part)


func test_the_choice_is_saved_and_anything_unreadable_means_high() -> void:
	Settings.graphics = _MEDIUM
	Settings.save()
	Settings.graphics = _HIGH
	Settings.load_all()
	assert_eq(Settings.graphics, _MEDIUM)
	for broken: Variant in ["low", 3, -1, 0.0, true, [0], null]:
		var file := ConfigFile.new()
		file.set_value("game", "graphics", broken)
		file.set_value("game", "heard", PackedStringArray(["first"]))
		file.save(Settings.path)
		Settings.load_all()
		assert_eq(Settings.graphics, _HIGH, str(broken))
		assert_eq(Settings.heard, PackedStringArray(["first"]), "the rest still loads")
	Settings.heard.clear()


func test_every_screen_and_small_view_shows_the_level() -> void:
	for scene: String in _SCREENS:
		Settings.graphics = _LOW
		Settings.save()
		var screen: Node = (load(scene) as PackedScene).instantiate()
		add_child(screen)
		await wait_process_frames(2)
		var views: Array[Node] = screen.find_children("*", "SubViewport", true, false)
		assert_eq(views.is_empty(), scene == Curtain.GAME, "the other two have menus with small views")
		views.append(get_tree().root)
		for level: Graphics.Level in [_LOW, _HIGH, _MEDIUM, _HIGH]:
			Settings.graphics = level
			if level != _LOW:
				# Low has to be there from the start, without anyone asking.
				Graphics.apply(get_tree())
			for view: Viewport in views:
				_check(view, Graphics.LOOKS[level], scene)
		screen.free()


func _check(view: Viewport, look: Dictionary, where: String) -> void:
	assert_almost_eq(view.scaling_3d_scale, look.scale as float, 0.001, where)
	assert_eq(view.msaa_3d, look.smoothing, where)
	assert_eq(view.find_world_3d().environment.glow_enabled, look.glow, where)


func test_the_panel_saves_and_shows_a_new_level_at_once() -> void:
	var panel: SettingsPanel = _SETTINGS.instantiate()
	add_child_autofree(panel)
	panel.open()
	assert_eq(panel._graphics.chosen(), _HIGH)
	for level: Graphics.Level in [_LOW, _MEDIUM, _HIGH]:
		var button: Button = panel._graphics._buttons[level]
		button.button_pressed = true
		button.pressed.emit()
		assert_eq(panel._graphics.chosen(), level)
		await wait_seconds(SettingsPanel._LIGHT_UP + 0.05)
		assert_eq(get_tree().root.msaa_3d, Graphics.LOOKS[level].smoothing)
		Settings.graphics = _HIGH
		Settings.load_all()
		assert_eq(Settings.graphics, level, "it was written to the file")
	Settings.graphics = _LOW
	panel.close()
	panel.open()
	assert_eq(panel._graphics.chosen(), _LOW, "it opens on the level in use")


func test_resetting_the_stars_keeps_the_level() -> void:
	Settings.graphics = _LOW
	var panel: SettingsPanel = _SETTINGS.instantiate()
	add_child_autofree(panel)
	panel.open()
	panel._reset_stars()
	assert_eq(Settings.graphics, _LOW)


## At 1080 pixels across, 126 is the smallest size that Android advises for a finger.
func test_the_panel_fits_and_its_buttons_suit_a_thumb() -> void:
	for height: int in [1920, 2340]:
		var phone := SubViewport.new()
		phone.size = Vector2i(1080, height)
		add_child_autofree(phone)
		var panel: SettingsPanel = _SETTINGS.instantiate()
		phone.add_child(panel)
		panel.open()
		await wait_process_frames(3)
		assert_true(Rect2(0, 0, 1080, height).encloses(panel._sheet.get_global_rect()), str(panel._sheet.get_global_rect()))
		for button: Button in panel._graphics._buttons:
			assert_gte(minf(button.size.x, button.size.y), 126.0)


func test_low_has_fewer_sparks_and_never_bends_the_picture() -> void:
	var game: Game = (load(Curtain.GAME) as PackedScene).instantiate()
	add_child_autofree(game)
	var lens: FxLens = game.effects._lens
	var amounts: Array[float] = []
	for level: Graphics.Level in [_LOW, _HIGH]:
		Settings.graphics = level
		game.effects.core_dropped(Vector3.UP)
		await wait_process_frames(2)
		assert_eq(lens._cover.visible, level == _HIGH)
		var swarm := FxSwarm.create(FxSwarm.SPARKS, &"streak")
		swarm.dress({"amount": 40.0})
		amounts.append(swarm.paint.get_shader_parameter(&"amount"))
		swarm.free()
	assert_eq(amounts, [20.0, 40.0] as Array[float])


## Each pile gets a world of its own, because only then does the same seed always settle the same way.
func test_a_pile_falls_and_collapses_the_same_at_every_level() -> void:
	var seen: Array[Array] = []
	for level: Graphics.Level in [_HIGH, _MEDIUM, _LOW]:
		Settings.graphics = level
		var world := SubViewport.new()
		world.own_world_3d = true
		add_child(world)
		await wait_physics_frames(1)
		var game: Game = (load(Curtain.GAME) as PackedScene).instantiate()
		world.add_child(game)
		await wait_physics_frames(90)
		var places: Array = game.pile.pieces().map(func(body: JunkBody) -> Transform3D: return body.transform)
		for tick: int in 480:
			if game.state != Game.State.READY:
				await get_tree().physics_frame
		var group: Array = game._biggest(game.groups).duplicate()
		game.tap(group)
		await wait_physics_frames(60)
		places.append_array(game.pile.pieces().map(func(body: JunkBody) -> Transform3D: return body.transform))
		seen.append([group, places])
		assert_almost_eq(world.scaling_3d_scale, Graphics.LOOKS[level].scale as float, 0.001)
		world.free()
	assert_gt(seen[0][1].size(), 150, "there was a pile to compare")
	assert_eq(seen[1], seen[0], "medium")
	assert_eq(seen[2], seen[0], "low")
