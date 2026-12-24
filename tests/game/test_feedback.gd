extends GutTest
## Feedback reacts to game events. It must obey comfort settings and never change the rules.

var game: Game
var buzzes: Array[int]


func before_each() -> void:
	Game.crushing_on = true
	Feedback.shake_on = true
	Feedback.vibration_on = true
	buzzes = []
	game = load("res://game/game.tscn").instantiate()
	add_child_autofree(game)
	game.feedback.vibrate = func(milliseconds: int, _strength: float) -> void: buzzes.append(milliseconds)
	await wait_physics_frames(2)


func after_all() -> void:
	Feedback.shake_on = true
	Feedback.vibration_on = true


func test_landing_vibrates_lightly_and_crushing_hits_harder() -> void:
	game.hud.drop_pressed.emit()
	await _wait_for_turn()
	assert_eq(buzzes.size(), 1)
	var landing: int = buzzes[0]
	_add_chain_setup()
	game.start_settling()
	await _wait_for_turn()
	assert_gt(buzzes[1], landing, "a crush must be stronger than a landing")
	assert_gt(buzzes[2], buzzes[1], "the second chain step must be stronger than the first")


func test_vibration_off_means_no_vibration() -> void:
	Feedback.vibration_on = false
	game.hud.drop_pressed.emit()
	await _wait_for_turn()
	_add_chain_setup()
	game.start_settling()
	await _wait_for_turn()
	assert_eq(buzzes, [] as Array[int])


func test_shake_moves_the_camera_then_stops() -> void:
	game.feedback.on_crushed([0], [], 1)
	await wait_process_frames(2)
	assert_ne(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)
	await wait_seconds(0.8)
	assert_eq(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)


func test_shake_off_keeps_the_camera_still() -> void:
	Feedback.shake_on = false
	game.feedback.on_crushed([0], [], 5)
	await wait_process_frames(2)
	assert_eq(Vector2(game.camera.h_offset, game.camera.v_offset), Vector2.ZERO)


func test_score_and_turns_are_the_same_without_feedback() -> void:
	game.feedback.free()
	_add_chain_setup()
	game.start_settling()
	await _wait_for_turn()
	assert_eq(game.score.scrap, 6 * 40 + 7 * 20 * 2)
	assert_eq(game.score.best_chain, 2)
	assert_eq(game.state, Game.State.PLACING)


func test_hum_plays_only_when_a_layer_is_nearly_full() -> void:
	game.feedback.on_measured([0.2, 0.0, 0.0, 0.0, 0.0, 0.0])
	assert_false(game.feedback.is_humming())
	game.feedback.on_measured([0.45, 0.0, 0.0, 0.0, 0.0, 0.0])
	assert_true(game.feedback.is_humming())
	game.feedback.on_measured([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	assert_false(game.feedback.is_humming())


func test_every_junk_type_has_a_landing_sound() -> void:
	for type: JunkType in JunkType.load_all():
		assert_not_null(type.landing_sound, type.name)


func test_effects_clean_up_after_themselves() -> void:
	var before: int = game.feedback.get_child_count()
	game.hud.drop_pressed.emit()
	await _wait_for_turn()
	_add_chain_setup()
	game.start_settling()
	await _wait_for_turn()
	await wait_seconds(2.5)
	assert_eq(game.feedback.get_child_count(), before)
	assert_no_new_orphans()


## Six slabs with seven crates on top: the slabs crush, then the crates fall and chain.
func _add_chain_setup() -> void:
	game.pile.crush(game.pile.bodies())
	var slab: JunkType = load("res://game/junk/battery_pack.tres")
	var crate: JunkType = load("res://game/junk/cargo_crate.tres")
	for x: float in [-0.9, 0.9]:
		for z: float in [-1.3, 0.0, 1.3]:
			game.pile.add(slab, Transform3D(Basis.IDENTITY, Vector3(x, 0.25, z)))
	for i: int in 7:
		@warning_ignore("integer_division")
		var at := Vector3((i % 3 - 1) * 1.3, 1.1, (i / 3 - 1) * 1.3)
		game.pile.add(crate, Transform3D(Basis.IDENTITY, at))


func _wait_for_turn() -> void:
	for i: int in 1800:
		if game.state in [Game.State.PLACING, Game.State.GAME_OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func test_hum_loops_without_a_click() -> void:
	# A click is a sudden bend in the wave. The hum's own tones bend far less than this.
	var hum: AudioStream = game.feedback.hum_sound()
	var playback: AudioStreamPlayback = hum.instantiate_playback()
	playback.start(0.0)
	var wave: PackedVector2Array = playback.mix_audio(1.0, int(AudioServer.get_mix_rate() * 2.5))
	var sharpest: float = 0.0
	# The first few samples start from silence, which is not part of the loop.
	for i: int in range(100, wave.size()):
		sharpest = maxf(sharpest, absf(wave[i].x - 2.0 * wave[i - 1].x + wave[i - 2].x))
	assert_gt(wave[wave.size() - 1].length() + wave[wave.size() - 50].length(), 0.0, "it must still be playing")
	assert_lt(sharpest, 0.01)
