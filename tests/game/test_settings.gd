extends GutTest
## Saving and loading the switches and stars.


func before_all() -> void:
	Settings.path = "user://test-settings.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.music_on = true
	Settings.shake_on = true
	Settings.stars.clear()
	Settings.heard.clear()


func test_everything_comes_back_after_saving() -> void:
	Settings.music_on = false
	Settings.shake_on = false
	Settings.earn(4, [true, false, true])
	Settings.music_on = true
	Settings.shake_on = true
	Settings.stars.clear()
	Settings.load_all()
	assert_false(Settings.music_on)
	assert_false(Settings.shake_on)
	assert_eq(Settings.stars_for(4), [true, false, true] as Array[bool])
	assert_eq(Settings.star_count(), 2)


func test_a_star_is_never_lost() -> void:
	Settings.earn(1, [true, true, false])
	Settings.earn(1, [true, false, true])
	assert_eq(Settings.stars_for(1), [true, true, true] as Array[bool])


func test_a_missing_or_broken_file_changes_nothing() -> void:
	Settings.load_all()
	assert_true(Settings.music_on)
	var file := ConfigFile.new()
	file.set_value("game", "music_on", "maybe")
	file.save(Settings.path)
	Settings.load_all()
	assert_true(Settings.music_on)


func test_chats_already_heard_come_back_after_saving() -> void:
	Settings.hear("first")
	Settings.hear("first")
	Settings.hear("toilet")
	Settings.heard.clear()
	Settings.load_all()
	assert_eq(Settings.heard, PackedStringArray(["first", "toilet"]))


func test_a_save_from_before_the_ship_keeps_its_stars() -> void:
	_write({"stars": {3: [true, false, true]}, "dump": 4})
	Settings.load_all()
	assert_eq(Settings.stars_for(3), [true, false, true] as Array[bool])
	assert_eq(Settings.heard.size(), 0)


func test_unreadable_values_are_skipped_and_the_rest_still_loads() -> void:
	_write({"stars": "lots", "shake_on": false, "heard": ["first"], "music_on": false})
	Settings.load_all()
	assert_eq(Settings.star_count(), 0)
	assert_false(Settings.shake_on)
	assert_eq(Settings.heard.size(), 0)
	assert_false(Settings.music_on)
	_write({"stars": 7, "heard": PackedStringArray(["first"])})
	Settings.load_all()
	assert_eq(Settings.heard, PackedStringArray(["first"]), "chats come after the stars in the file")


func test_damaged_stars_lose_only_the_damaged_part() -> void:
	_write({"stars": {0: [true], 1: "all", 2: [true, "yes", true, true], "three": [true, true, true], 4: []}})
	Settings.load_all()
	assert_eq(Settings.stars_for(0), [true, false, false] as Array[bool])
	assert_eq(Settings.stars_for(1), [false, false, false] as Array[bool])
	assert_eq(Settings.stars_for(2), [true, false, true] as Array[bool])
	assert_eq(Settings.stars_for(4), [false, false, false] as Array[bool])
	assert_eq(Settings.star_count(), 3)
	Settings.earn(0, [true, true, false])
	assert_eq(Settings.stars_for(0), [true, true, false] as Array[bool])


func _write(values: Dictionary[String, Variant]) -> void:
	var file := ConfigFile.new()
	for key: String in values:
		file.set_value("game", key, values[key])
	file.save(Settings.path)
