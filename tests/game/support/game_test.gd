class_name GameTest
extends GutTest
## What tests of the screens share: a save file of their own, a phone to show a screen on, and ways to press it.
## Everything is put back after each test. A script with its own after_each has to call super().

## A phone as tall as most, and the shortest one that everything has to fit on.
const PHONE: Vector2i = Vector2i(1080, 2340)
const SHORT_PHONE: Vector2i = Vector2i(1080, 1920)
## Every mood that each of the crew has a portrait for.
const MOODS: Dictionary[StringName, Array] = {
	&"captain": [&"proud", &"smug", &"sheepish"],
	&"pip": [&"tired", &"amused", &"alarmed"],
	&"clause": [&"blank", &"suspicious", &"delighted"],
}


func before_all() -> void:
	forget()


func after_each() -> void:
	forget()
	Settings.music_on = true
	Settings.sound_on = true
	Settings.shake_on = true
	Settings.vibration_on = true
	Settings.festive_on = true
	Settings.graphics = Graphics.Level.HIGH
	Game.with_treasure = true
	Ship._seen = -1
	Engine.time_scale = 1.0
	Curtain.home = Curtain.SHIP
	if Curtain.is_running():
		Curtain._running.free()


## Back to someone who has never played. It never touches the player's own file.
func forget() -> void:
	Settings.path = "user://test-settings.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.seen_help = false
	Settings.stars.clear()
	Settings.heard.clear()
	Game.choose(Dumps.SURPRISE)
	Hud._results = 0


## Saves the first star of some dumps, and their golden toilet if asked.
func beat(dumps: Array, with_toilet: bool = false) -> void:
	for dump: int in dumps:
		Settings.stars[dump] = [true, false, with_toilet]
	Settings.save()


func open_phone(size: Vector2i = PHONE) -> SubViewport:
	var phone := SubViewport.new()
	phone.size = size
	phone.own_world_3d = true
	add_child_autofree(phone)
	return phone


## Shows a scene on a phone of its own.
func open_screen(scene: String, size: Vector2i = PHONE) -> Node:
	var screen: Node = (load(scene) as PackedScene).instantiate()
	open_phone(size).add_child(screen)
	return screen


## A finger down and up again, as the phone sends it.
func tap(screen: Node, at: Vector2) -> void:
	for is_down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = is_down
		touch.position = at
		screen.get_viewport().push_input(touch)


func press(screen: Node, button: String) -> void:
	(screen.get_node(button) as Button).pressed.emit()


## Where the curtain is taking the player. It stops before the scene changes, which would take the tests with it.
func caught() -> String:
	if not Curtain.is_running():
		return ""
	Curtain._running.queue_free()
	return Curtain._running._scene
