extends GutTest
## The sound player: it must never fail, repeat itself endlessly or make a racket.


func before_each() -> void:
	Sound.apply_settings()
	await wait_process_frames(2)


func after_each() -> void:
	Settings.sound_on = true
	Settings.music_on = true
	Settings.festive_on = true
	Sound.apply_settings()
	Sound.stop_music(0.0)
	Sound.release()


func test_every_sound_has_a_file() -> void:
	for sound: StringName in Sound._LEVELS:
		assert_false((_player()._sounds[sound] as Array).is_empty(), "%s has no file" % sound)


## Squeezed files click each time they start again, so their import settings must stay lossless.
func test_loops_are_not_compressed() -> void:
	for sound: StringName in Sound._CORE_LAYERS + ([&"hum"] as Array[StringName]):
		var stream: AudioStreamWAV = _player()._sounds[sound][0]
		assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, sound)
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, sound)


## Godot plays the frame at loop_end too. If there is none, Android closes the game.
func test_loops_end_inside_their_sound() -> void:
	for sound: StringName in Sound._CORE_LAYERS + ([&"hum"] as Array[StringName]):
		var stream: AudioStreamWAV = _player()._sounds[sound][0]
		var frame: int = 4 if stream.stereo else 2
		assert_gt(stream.loop_end, 0, sound)
		assert_lt(stream.loop_end * frame, stream.data.size(), sound)
		assert_eq(stream.data.slice(stream.loop_end * frame), stream.data.slice(0, frame), sound)


func test_every_sound_plays() -> void:
	for size: int in [1, 3, 6, 12, 40]:
		Sound.press(size)
		Sound.release()
		for kind: String in ["crate", "toilet", "helmet", "rocket", "sofa", "no such junk"]:
			Sound.swell(kind, size, 1)
			Sound.collapse(kind, size, 1)
			Sound.landing(kind, size)
	for chain: int in [2, 5, 30]:
		Sound.collapse("crate", 4, chain)
	for number: int in [1, 2, 3]:
		Sound.star(number)
	for play: Callable in [
		Sound.refuse, Sound.pile_shaken, Sound.rescue, Sound.core_dropped, Sound.drain,
		Sound.core_exploded, Sound.toilet_beamed, Sound.toilet_flushed, Sound.win, Sound.lose,
		Sound.ui_tap, Sound.ui_back, Sound.whoosh
	]:
		play.call()
	Sound.play_music(&"no such track")
	await wait_process_frames(2)
	assert_gt(_busy(_player()._voices), 0)


func test_there_is_only_one_player() -> void:
	Sound.ui_tap()
	Sound.whoosh()
	assert_eq(get_tree().root.find_children("Sound*", "Sound", false, false).size(), 1)


func test_collapses_come_in_three_sizes() -> void:
	assert_eq([3, 5, 6, 9, 10, 30].map(Sound.size_name),
		[&"small", &"small", &"medium", &"medium", &"huge", &"huge"])


func test_the_hardest_landing_wins_and_only_a_few_play_at_once() -> void:
	var player: Sound = _player()
	Sound.landing("crate", 2.0)
	Sound.landing("sofa", 8.0)
	Sound.landing("rocket", 3.0)
	assert_eq(player._landing_kind, "sofa")
	for i: int in 200:
		Sound.landing("sofa", 8.0)
		player._play_hardest_landing(1.0)
	assert_eq(_busy(player._landing_voices), Sound._LANDING_VOICES)


func test_the_core_goes_quiet_when_nobody_mentions_it() -> void:
	var player: Sound = _player()
	for i: int in 60:
		Sound.core_near(1.0)
		player._follow_core(0.05)
	assert_eq(_busy(player._core_loops), 3)
	for i: int in 60:
		player._follow_core(0.05)
	assert_eq(_busy(player._core_loops), 0)


func test_the_switches_work_at_once() -> void:
	Settings.sound_on = false
	Settings.music_on = false
	Sound.apply_settings()
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Sfx")))
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")))
	Settings.sound_on = true
	Settings.music_on = true
	Sound.apply_settings()
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Sfx")))
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")))


func test_asking_for_the_same_music_does_not_start_it_again() -> void:
	if not ResourceLoader.exists("res://game/audio/music/play_1.ogg"):
		pending("The music has not been added yet")
		return
	Sound.play_music(&"play")
	var player: Sound = _player()
	var deck: int = player._music._deck
	var track: StringName = player._music._track
	await wait_seconds(0.2)
	Sound.play_music(&"play")
	assert_eq(player._music._deck, deck)
	assert_eq(player._music._track, track)
	assert_gt(player._music._decks[deck].get_playback_position(), 0.0)


func test_the_menu_has_a_festive_tune() -> void:
	if not ResourceLoader.exists("res://game/audio/music/menu_festive.ogg"):
		pending("The music has not been added yet")
		return
	Sound.play_music(&"menu")
	assert_eq(_player()._music._track, &"menu_festive")
	Settings.festive_on = false
	_player().apply_festive()
	assert_eq(_player()._music._track, &"menu")
	Sound.play_music(&"play")
	_player().apply_festive()
	assert_true(_player()._music._track in MusicPlayer._PLAY_TRACKS)


func _player() -> Sound:
	return Sound._me


func _busy(players: Array[AudioStreamPlayer]) -> int:
	return players.filter(func(player: AudioStreamPlayer) -> bool: return player.playing).size()
