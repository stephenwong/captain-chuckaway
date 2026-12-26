class_name MusicPlayer
extends Node
## The music, and the tunes for winning and losing. Only Sound uses this. Everything else calls Sound.

const _FOLDER: String = "res://game/audio/music/"
const _MUSIC_LEVEL: float = -8.0
## The menu has no booms to leave room for, so its tune may be louder.
const _MENU_BOOST: float = 1.6
const _CROSSFADE: float = 0.6
const _PLAY_TRACKS: Array[StringName] = [&"play_1", &"play_2"]
const _MENU_TRACKS: Array[StringName] = [&"menu", &"menu_festive"]

## The tunes for winning and losing. Loading one as the results slide in would make them stutter.
var _jingles: Dictionary[StringName, AudioStream] = {}
var _jingle := AudioStreamPlayer.new()
var _jingle_fade: Tween
## Two players, so that one track can fade into the next.
var _decks: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _deck: int = 0
var _deck_fades: Array[Tween] = [null, null]
var _track: StringName = &""
var _next_play_track: int = 0
var _dip: Tween
var _is_away: bool = false


func _ready() -> void:
	for jingle: StringName in [&"win", &"lose"]:
		if _has_track(jingle):
			_jingles[jingle] = load(_music_path(jingle))
	for deck: AudioStreamPlayer in _decks:
		deck.bus = &"Music"
		add_child(deck)
	_jingle.bus = &"Sfx"
	add_child(_jingle)
	_set_music_level(0.0)


## Matches the switches. The music also waits while the player is away in another app.
func apply(is_away: bool) -> void:
	_is_away = is_away
	for deck: AudioStreamPlayer in _decks:
		deck.stream_paused = _is_away or not Settings.music_on
	if not Settings.sound_on:
		lift_dip()


## Swaps the menu tune at once when the festive switch changes.
func swap_festive() -> void:
	if _track in _MENU_TRACKS:
		change_track(&"menu")


func change_track(track: StringName) -> void:
	if track == &"play":
		if _track in _PLAY_TRACKS and not _has_gone_round():
			return
		track = _PLAY_TRACKS[_next_play_track]
		_next_play_track = 1 - _next_play_track
		if not _has_track(track):
			track = _PLAY_TRACKS[_next_play_track]
	elif track == &"menu" and Settings.festive_on and _has_track(&"menu_festive"):
		track = &"menu_festive"
	if track == _track or not _has_track(track):
		return
	fade_out(_CROSSFADE)
	_track = track
	_deck = 1 - _deck
	var deck: AudioStreamPlayer = _decks[_deck]
	var stream: AudioStreamOggVorbis = load(_music_path(track))
	stream.loop = true
	deck.stream = stream
	deck.volume_linear = 0.0
	deck.play()
	deck.stream_paused = _is_away or not Settings.music_on
	_fade_deck(_deck, _MENU_BOOST if track in _MENU_TRACKS else 1.0, _CROSSFADE)


func fade_out(fade: float) -> void:
	_track = &""
	_fade_deck(_deck, 0.0, fade)


## The music steps back for a big moment, waits, then returns.
func dip(depth: float, hold: float, back: float) -> void:
	# With the sound switched off there is nothing to make room for.
	if not Settings.sound_on:
		return
	if _dip != null:
		_dip.kill()
	_dip = _new_fade()
	_dip.tween_method(_set_music_level, _music_level(), depth, 0.09)
	_dip.tween_interval(hold)
	_dip.tween_method(_set_music_level, depth, 0.0, back).set_trans(Tween.TRANS_SINE)


## Ends a dip early, over the same time as a change of track.
func lift_dip() -> void:
	if _dip != null:
		_dip.kill()
	_dip = _new_fade()
	_dip.tween_method(_set_music_level, _music_level(), 0.0, _CROSSFADE)


## Plays the tune for winning or losing, this loud. Returns false if there is no such file.
func play_jingle(jingle: StringName, volume_db: float) -> bool:
	if not _jingles.has(jingle):
		return false
	var tune: AudioStream = _jingles[jingle]
	dip(-40.0, tune.get_length() - 0.4, 1.5)
	if Settings.sound_on:
		if _jingle_fade != null:
			_jingle_fade.kill()
		_jingle.stream = tune
		_jingle.volume_db = volume_db
		_jingle.play()
	return true


## The next scene has its own music, so the tune fades away and the music comes straight back.
func end_jingle() -> void:
	if _jingle.playing:
		_jingle_fade = _new_fade()
		_jingle_fade.tween_property(_jingle, "volume_linear", 0.0, _CROSSFADE)
		_jingle_fade.tween_callback(_jingle.stop)
	lift_dip()


func _music_path(track: StringName) -> String:
	return _FOLDER + track + ".ogg"


func _has_track(track: StringName) -> bool:
	return ResourceLoader.exists(_music_path(track))


## True once the track has played right through, so the next pile may have the other one.
func _has_gone_round() -> bool:
	return _decks[_deck].get_stream_playback().get_loop_count() > 0


func _fade_deck(index: int, volume: float, time: float) -> void:
	var deck: AudioStreamPlayer = _decks[index]
	if _deck_fades[index] != null:
		_deck_fades[index].kill()
	_deck_fades[index] = _new_fade()
	_deck_fades[index].tween_property(deck, "volume_linear", volume, time)
	if volume == 0.0:
		_deck_fades[index].tween_callback(deck.stop)


func _music_level() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")) - _MUSIC_LEVEL


func _set_music_level(dip: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Music"), _MUSIC_LEVEL + dip)


func _new_fade() -> Tween:
	return create_tween().set_ignore_time_scale()
