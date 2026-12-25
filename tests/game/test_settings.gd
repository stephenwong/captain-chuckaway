extends GutTest
## Saving and loading the switches and stars.


func before_all() -> void:
	Settings.path = "user://test-settings.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.music_on = true
	Settings.dump = 0
	Settings.stars.clear()


func test_everything_comes_back_after_saving() -> void:
	Settings.music_on = false
	Settings.dump = 4
	Settings.earn(4, [true, false, true])
	Settings.music_on = true
	Settings.dump = 0
	Settings.stars.clear()
	Settings.load_all()
	assert_false(Settings.music_on)
	assert_eq(Settings.dump, 4)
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
