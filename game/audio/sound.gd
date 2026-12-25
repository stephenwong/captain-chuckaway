class_name Sound
extends Node
## Every sound and all the music. Call the static functions from anywhere.

const _SFX_FOLDER: String = "res://game/audio/sfx/"
const _MUSIC_FOLDER: String = "res://game/audio/music/"

## How loud each sound is in the mix, in decibels. The files themselves are all equally loud,
## so this list is the place to change the balance.
const _LEVELS: Dictionary[StringName, float] = {
	&"boom_small": -8.5, &"boom_medium": -3.5, &"boom_huge": 4.0,
	&"swell_small": -15.0, &"swell_medium": -11.0, &"swell_huge": -7.0,
	&"implode_crate": -8.0, &"implode_toilet": -8.0, &"implode_sofa": -8.0,
	&"implode_helmet": -8.0, &"implode_rocket": -8.0,
	&"land_crate": -11.0, &"land_toilet": -12.0, &"land_sofa": -11.0,
	&"land_helmet": -13.0, &"land_rocket": -12.0,
	&"press": -9.5, &"hum": -14.0, &"refuse": -10.0,
	&"chain": -6.0, &"big": -9.0, &"star": -2.0,
	&"pile_shaken": -3.0, &"rescue": -8.0,
	&"core_low": -13.0, &"core_middle": -12.0, &"core_high": -13.0,
	&"core_dropped": -1.0, &"drain": -3.0, &"core_exploded": 4.0,
	&"toilet_beamed": -4.0, &"toilet_flushed": -4.0,
	&"win": -2.0, &"lose": 0.0,
	&"ui_tap": -8.0, &"ui_back": -8.0, &"whoosh": -12.0,
}
const _CORE_LAYERS: Array[StringName] = [&"core_low", &"core_middle", &"core_high"]
const _MUSIC_LEVEL: float = -8.0
## The menu has no booms to leave room for, so its tune may be louder.
const _MENU_BOOST: float = 1.6
const _CROSSFADE: float = 0.6
const _PLAY_TRACKS: Array[StringName] = [&"play_1", &"play_2"]
const _MENU_TRACKS: Array[StringName] = [&"menu", &"menu_festive"]

const _MEDIUM: int = 6
const _HUGE: int = 10
const _SMALLEST_GROUP: int = 3
## For each size of collapse: how far the music dips in decibels, and how long it stays down.
const _DIPS: Dictionary[StringName, Vector2] = {
	&"small": Vector2(-9.0, 0.45), &"medium": Vector2(-14.0, 0.8), &"huge": Vector2(-22.0, 1.5),
}

const _VOICES: int = 18
const _LANDING_VOICES: int = 6
const _LANDING_GAP: float = 0.04
const _SOFTEST_LANDING: float = 1.5
const _HARDEST_LANDING: float = 9.0
## The core's hum fades by itself if nobody has mentioned the core for this long.
const _CORE_FORGOTTEN: float = 0.25

static var _me: Sound

var _sounds: Dictionary[StringName, Array] = {}
## The tunes for winning and losing. Loading one as the results slide in would make them stutter.
var _jingles: Dictionary[StringName, AudioStream] = {}
var _jingle: AudioStreamPlayer
var _jingle_fade: Tween
var _last_version: Dictionary[StringName, int] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _landing_voices: Array[AudioStreamPlayer] = []
## The hardest landing since the last one was played.
var _landing_kind: String = ""
var _landing_speed: float = 0.0
var _landing_wait: float = 0.0

var _ticks: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _hum_fade: Tween

var _core_loops: Array[AudioStreamPlayer] = []
var _core_wanted: float = 0.0
var _core_now: float = 0.0
var _core_age: float = 0.0

## Two players, so that one track can fade into the next.
var _decks: Array[AudioStreamPlayer] = []
var _deck: int = 0
var _deck_fades: Array[Tween] = [null, null]
var _track: StringName = &""
var _next_play_track: int = 0
var _dip: Tween
var _is_away: bool = false


## Starts a track, or carries on if it is already playing. "play" takes turns between its tracks.
static func play_music(track: StringName) -> void:
	_do(func(me: Sound) -> void:
		# Each scene starts by choosing its music, and nothing is being pressed yet.
		me._release()
		me._end_jingle()
		me._change_track(track))


static func stop_music(fade: float = 0.4) -> void:
	_do(func(me: Sound) -> void: me._fade_out(fade))


## Call after changing Settings.music_on or Settings.sound_on.
static func apply_settings() -> void:
	_do(func(me: Sound) -> void: me._apply())


## A finger rests on a group.
static func press(size: int) -> void:
	_do(func(me: Sound) -> void: me._press(size))


static func release() -> void:
	_do(func(me: Sound) -> void: me._release())


static func refuse() -> void:
	_do(func(me: Sound) -> void: me._play(&"refuse", 0.0, randf_range(0.96, 1.05)))


## The suck-in. Call it Implosion.SWELL before the collapse.
static func swell(_kind: String, size: int, chain: int) -> void:
	_do(func(me: Sound) -> void:
		var how_big: StringName = size_name(size)
		me._dip_music(_DIPS[how_big].x, _DIPS[how_big].y + 0.14, 0.8)
		me._play("swell_" + how_big, 0.0, _deeper(chain)))


## The hit itself. Chains get deeper and louder booms, under a note that climbs.
static func collapse(kind: String, size: int, chain: int) -> void:
	_do(func(me: Sound) -> void: me._collapse(kind, size, chain))


static func landing(kind: String, speed: float) -> void:
	_do(func(me: Sound) -> void: me._hear_landing(kind, speed))


static func pile_shaken() -> void:
	_do(func(me: Sound) -> void: me._play(&"pile_shaken"))


static func rescue() -> void:
	_do(func(me: Sound) -> void: me._play(&"rescue"))


## How near the core is to the hatch, from 0 to 1. Call it every frame.
static func core_near(amount: float) -> void:
	_do(func(me: Sound) -> void:
		me._core_wanted = amount
		me._core_age = 0.0)


static func core_dropped() -> void:
	_do(func(me: Sound) -> void:
		me._dip_music(-30.0, 1.5, 1.0)
		me._play(&"core_dropped"))


## The pile swirls away through the hatch. Call it 1.55 seconds before core_exploded.
static func drain() -> void:
	_do(func(me: Sound) -> void:
		me._dip_music(-40.0, 2.0, 1.5)
		me._play(&"drain"))


static func core_exploded() -> void:
	_do(func(me: Sound) -> void:
		me._dip_music(-40.0, 3.0, 1.5)
		me._play(&"core_exploded"))


static func toilet_beamed() -> void:
	_do(func(me: Sound) -> void:
		me._dip_music(-18.0, 2.0, 1.0)
		me._play(&"toilet_beamed"))


static func toilet_flushed() -> void:
	_do(func(me: Sound) -> void:
		me._dip_music(-18.0, 1.8, 1.0)
		me._play(&"toilet_flushed"))


## The first, second or third star lands.
static func star(number: int) -> void:
	_do(func(me: Sound) -> void: me._play(&"star", 0.0, 1.0, number - 1))


static func win() -> void:
	_do(func(me: Sound) -> void: me._play_jingle(&"win"))


static func lose() -> void:
	_do(func(me: Sound) -> void: me._play_jingle(&"lose"))


static func ui_tap() -> void:
	_do(func(me: Sound) -> void: me._play(&"ui_tap", 0.0, randf_range(0.97, 1.04)))


static func ui_back() -> void:
	_do(func(me: Sound) -> void: me._play(&"ui_back", 0.0, randf_range(0.97, 1.04)))


static func whoosh() -> void:
	_do(func(me: Sound) -> void: me._play(&"whoosh", 0.0, randf_range(0.92, 1.1)))


## Which of the three collapses a group makes.
static func size_name(size: int) -> StringName:
	if size >= _HUGE:
		return &"huge"
	return &"medium" if size >= _MEDIUM else &"small"


## Runs an action on the one sound player, which is made the first time anything needs it.
static func _do(action: Callable) -> void:
	if not is_instance_valid(_me):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			return
		_me = Sound.new()
		_me.name = "Sound"
		# The tree may be busy changing scenes, so join it when it is free.
		tree.root.add_child.call_deferred(_me)
	if _me.is_node_ready():
		action.call(_me)
	else:
		_me.ready.connect(action.bind(_me), CONNECT_ONE_SHOT)


static func _deeper(chain: int) -> float:
	return maxf(0.72, 1.0 - 0.06 * (chain - 1))


func _init() -> void:
	# Music and button clicks carry on while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	for sound: StringName in _LEVELS:
		_sounds[sound] = _load_versions(sound)
	for jingle: StringName in [&"win", &"lose"]:
		if _has_track(jingle):
			_jingles[jingle] = load(_music_path(jingle))
	for i: int in _VOICES:
		_voices.append(_add_player(&"Sfx"))
	for i: int in _LANDING_VOICES:
		_landing_voices.append(_add_player(&"Sfx"))
	for i: int in 2:
		_decks.append(_add_player(&"Music"))
	_ticks = _add_player(&"Sfx")
	_hum = _add_loop(&"hum")
	_jingle = _add_player(&"Sfx")
	for sound: StringName in _CORE_LAYERS:
		_core_loops.append(_add_loop(sound))
	_set_music_level(0.0)
	_apply()


func _process(delta: float) -> void:
	_play_hardest_landing(delta)
	_follow_core(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		_is_away = what == NOTIFICATION_APPLICATION_PAUSED
		if is_node_ready():
			_apply()


## Swaps the menu tune at once when the festive switch changes. Settings calls this by name.
func apply_festive() -> void:
	if _track in _MENU_TRACKS:
		_change_track(&"menu")


func _apply() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Sfx"), not Settings.sound_on)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), not Settings.music_on)
	for deck: AudioStreamPlayer in _decks:
		deck.stream_paused = _is_away or not Settings.music_on
	if not Settings.sound_on:
		_lift_dip()


## A sound is one file, or several versions of itself that end in _1, _2 and so on.
func _load_versions(sound: StringName) -> Array[AudioStream]:
	var found: Array[AudioStream] = []
	var single: String = _SFX_FOLDER + sound + ".wav"
	if ResourceLoader.exists(single):
		found.append(load(single))
		return found
	var path: String = _SFX_FOLDER + sound + "_%d.wav"
	while ResourceLoader.exists(path % (found.size() + 1)):
		found.append(load(path % (found.size() + 1)))
	return found


func _add_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _add_loop(sound: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = _add_player(&"Sfx")
	var stream: AudioStreamWAV = _sounds[sound][0]
	if stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		_close_loop(stream)
	player.stream = stream
	player.volume_linear = 0.0
	return player


## Godot plays the frame at loop_end as well, then carries on from the second frame. So the loop
## needs a copy of its first frame at the end. Without one it reads past the end of the sound,
## which a computer lets pass but Android closes the game for.
func _close_loop(stream: AudioStreamWAV) -> void:
	var frame: int = 4 if stream.stereo else 2
	var sound: PackedByteArray = stream.data
	stream.loop_end = floori(sound.size() / float(frame))
	sound.append_array(sound.slice(0, frame))
	stream.data = sound
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD


## Louder is in decibels, on top of the sound's level in the mix.
func _play(sound: StringName, louder: float = 0.0, pitch: float = 1.0, version: int = -1) -> void:
	_start(_free_voice(), sound, louder, pitch, version)


func _start(
		player: AudioStreamPlayer, sound: StringName, louder: float, pitch: float, version: int = -1
) -> void:
	var versions: Array = _sounds.get(sound, [])
	if versions.is_empty() or not Settings.sound_on:
		return
	player.stream = versions[_pick(sound, versions.size()) if version < 0 else mini(version, versions.size() - 1)]
	player.volume_db = _LEVELS[sound] + louder
	player.pitch_scale = pitch
	player.play()


## Never the same version twice in a row.
func _pick(sound: StringName, count: int) -> int:
	var last: int = _last_version.get(sound, 0)
	var version: int = (last + randi_range(1, maxi(count - 1, 1))) % count
	_last_version[sound] = version
	return version


## When every voice is busy, the one that started first is cut off.
func _free_voice() -> AudioStreamPlayer:
	var chosen: int = _next_voice
	for i: int in _VOICES:
		if not _voices[(_next_voice + i) % _VOICES].playing:
			chosen = (_next_voice + i) % _VOICES
			break
	_next_voice = (chosen + 1) % _VOICES
	return _voices[chosen]


func _press(size: int) -> void:
	_start(_ticks, &"press", 0.0, 1.0, maxi(size - _SMALLEST_GROUP, 0))
	_fade_hum(minf(0.5 + 0.06 * size, 1.1), 0.12)


func _release() -> void:
	_fade_hum(0.0, 0.08)


func _fade_hum(amount: float, time: float) -> void:
	if _hum_fade != null:
		_hum_fade.kill()
	if amount > 0.0 and not _hum.playing:
		_hum.play()
	_hum_fade = _new_fade()
	_hum_fade.tween_property(_hum, "volume_linear", amount * db_to_linear(_LEVELS[&"hum"]), time)
	if amount == 0.0:
		_hum_fade.tween_callback(_hum.stop)


func _collapse(kind: String, size: int, chain: int) -> void:
	_ticks.stop()
	var fullness: float = clampf(inverse_lerp(3.0, 12.0, size), 0.0, 1.0)
	var chained: float = minf(chain - 1.0, 4.0)
	_play("boom_" + size_name(size), chained, _deeper(chain) * randf_range(0.98, 1.02))
	_play("implode_" + kind, lerpf(-3.0, 3.0, fullness), lerpf(1.1, 0.86, fullness) * randf_range(0.97, 1.03))
	if chain > 1:
		_play(&"chain", 0.0, 1.0, chain - 2)
	elif size >= _MEDIUM:
		_play(&"big", 2.0 * fullness)


## Junk lands in heaps, so only the hardest landing is kept until the next one may play.
func _hear_landing(kind: String, speed: float) -> void:
	if speed > _landing_speed:
		_landing_kind = kind
		_landing_speed = speed


func _play_hardest_landing(delta: float) -> void:
	_landing_wait -= delta
	if _landing_speed == 0.0 or _landing_wait > 0.0:
		return
	var hardness: float = clampf(
		inverse_lerp(_SOFTEST_LANDING, _HARDEST_LANDING, _landing_speed), 0.0, 1.0)
	for voice: AudioStreamPlayer in _landing_voices:
		if not voice.playing:
			_start(voice, "land_" + _landing_kind, lerpf(-11.0, 1.0, sqrt(hardness)), randf_range(0.9, 1.1))
			break
	_landing_speed = 0.0
	_landing_wait = _LANDING_GAP


## Three layers fade in one after another, so the hum seems to climb but stays in tune.
func _follow_core(delta: float) -> void:
	_core_age += delta
	var wanted: float = _core_wanted if _core_age < _CORE_FORGOTTEN else 0.0
	_core_now = move_toward(_core_now, wanted, delta * 1.5)
	for i: int in _core_loops.size():
		var layer: AudioStreamPlayer = _core_loops[i]
		var strength: float = smoothstep(0.1 + 0.27 * i, 0.55 + 0.225 * i, _core_now)
		if strength > 0.0:
			layer.volume_linear = strength * db_to_linear(_LEVELS[_CORE_LAYERS[i]])
			if not layer.playing:
				layer.play()
		elif layer.playing:
			layer.stop()


func _change_track(track: StringName) -> void:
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
	_fade_out(_CROSSFADE)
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


func _music_path(track: StringName) -> String:
	return _MUSIC_FOLDER + track + ".ogg"


func _has_track(track: StringName) -> bool:
	return ResourceLoader.exists(_music_path(track))


## True once the track has played right through, so the next pile may have the other one.
func _has_gone_round() -> bool:
	return _decks[_deck].get_stream_playback().get_loop_count() > 0


func _fade_out(fade: float) -> void:
	_track = &""
	_fade_deck(_deck, 0.0, fade)


func _fade_deck(index: int, volume: float, time: float) -> void:
	var deck: AudioStreamPlayer = _decks[index]
	if _deck_fades[index] != null:
		_deck_fades[index].kill()
	_deck_fades[index] = _new_fade()
	_deck_fades[index].tween_property(deck, "volume_linear", volume, time)
	if volume == 0.0:
		_deck_fades[index].tween_callback(deck.stop)


## The music steps back for a big moment, waits, then returns.
func _dip_music(depth: float, hold: float, back: float) -> void:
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
func _lift_dip() -> void:
	if _dip != null:
		_dip.kill()
	_dip = _new_fade()
	_dip.tween_method(_set_music_level, _music_level(), 0.0, _CROSSFADE)


func _music_level() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")) - _MUSIC_LEVEL


func _set_music_level(dip: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Music"), _MUSIC_LEVEL + dip)


## A tune from the music folder comes first. The home-made one is used if there is none.
func _play_jingle(jingle: StringName) -> void:
	if not _jingles.has(jingle):
		_dip_music(-40.0, 2.0, 1.5)
		_play(jingle)
		return
	var tune: AudioStream = _jingles[jingle]
	_dip_music(-40.0, tune.get_length() - 0.4, 1.5)
	if Settings.sound_on:
		if _jingle_fade != null:
			_jingle_fade.kill()
		_jingle.stream = tune
		_jingle.volume_db = _LEVELS[jingle]
		_jingle.play()


## The next scene has its own music, so the tune fades away and the music comes straight back.
func _end_jingle() -> void:
	if _jingle.playing:
		_jingle_fade = _new_fade()
		_jingle_fade.tween_property(_jingle, "volume_linear", 0.0, _CROSSFADE)
		_jingle_fade.tween_callback(_jingle.stop)
	_lift_dip()


func _new_fade() -> Tween:
	return create_tween().set_ignore_time_scale()
