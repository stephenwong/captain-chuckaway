class_name PlayTest
extends GameTest
## What tests of the pile screen share: a pile that is always the same, and ways to play it.

const SEED: int = 1101

var game: Game
var buzzes: Array[int]


func before_each() -> void:
	Game.pile_seed = SEED
	Game.with_treasure = false
	buzzes = []
	_start_game()


func _start_game() -> void:
	game = (load(Curtain.GAME) as PackedScene).instantiate()
	add_child_autofree(game)
	game.effects.vibrate = func(milliseconds: int) -> void: buzzes.append(milliseconds)


func _wait_for_turn() -> void:
	for frame: int in 2400:
		if game.state in [Game.State.READY, Game.State.OVER]:
			return
		await wait_physics_frames(1)
	fail_test("the turn never finished")


func _play_until_over() -> void:
	for turn: int in Game.taps + 1:
		Engine.time_scale = 4.0
		await _wait_for_turn()
		if game.state == Game.State.OVER:
			return
		game.tap(game.groups.pick_random())


func _add_frozen(type: JunkType, at: Vector3, turn: float = 0.0) -> void:
	game.pile.add(type, Transform3D(Basis(Vector3.UP, turn), at)).freeze = true


func _drop_core() -> void:
	game.pile.core.position = Vector3(0, -0.2, 0)
	game.pile.core.reset_physics_interpolation()
