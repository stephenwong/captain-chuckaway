class_name Settings
extends RefCounted
## The switches and records kept on the phone between runs.

## Changed in tests, so that they never touch the player's own file.
static var path: String = "user://chuckaway.cfg"

static var music_on: bool = true
static var sound_on: bool = true
static var shake_on: bool = true
static var vibration_on: bool = true
static var festive_on: bool = true
## True once the player has seen how to play.
static var seen_help: bool = false
## The dump that Play continues from.
static var dump: int = 0
## Stars earned in each dump, as three yes or no values. A star is never lost.
static var stars: Dictionary[int, Array] = {}

const _SECTION: String = "game"
const _KEPT: Array[String] = [
	"music_on", "sound_on", "shake_on", "vibration_on", "festive_on", "seen_help", "dump", "stars"
]


static func load_all() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var script: GDScript = Settings
	for key: String in _KEPT:
		var value: Variant = file.get_value(_SECTION, key, script.get(key))
		if key == "stars":
			stars.assign(value)
		elif typeof(value) == typeof(script.get(key)):
			script.set(key, value)


static func save() -> void:
	var file := ConfigFile.new()
	var script: GDScript = Settings
	for key: String in _KEPT:
		file.set_value(_SECTION, key, script.get(key))
	file.save(path)


static func stars_for(index: int) -> Array[bool]:
	var found: Array[bool] = []
	found.assign(stars.get(index, [false, false, false]))
	return found


## Adds newly earned stars to those already saved for a dump.
static func earn(index: int, earned: Array[bool]) -> void:
	stars[index] = LevelRun.keep_stars(stars_for(index), earned)
	save()


static func star_count() -> int:
	var total: int = 0
	for index: int in stars:
		total += stars[index].count(true)
	return total
