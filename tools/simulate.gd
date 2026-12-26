extends SceneTree
## Plays practice piles by itself to check balance. Use simulate.sh to run many at once.
## PLAYER is core, treasure, lowest or random. TREASURE=0 leaves it out. SEED and RUNS pick the piles.
## TAPS and LAYERS (such as 1,2) and BEAM (a height) try other piles.

const _FRAME_LIMIT: int = 20000


func _init() -> void:
	var player: String = OS.get_environment("PLAYER")
	Game.with_treasure = OS.get_environment("TREASURE") != "0"
	if OS.has_environment("TAPS"):
		Game.TAPS = int(OS.get_environment("TAPS"))
	if OS.has_environment("LAYERS"):
		Pile.treasure_layers.assign(Array(OS.get_environment("LAYERS").split(",")).map(func(layer: String) -> int: return int(layer)))
	if OS.has_environment("BEAM"):
		RescueBeam.height = float(OS.get_environment("BEAM"))
	if OS.has_environment("TALL"):
		RescueBeam.tall = float(OS.get_environment("TALL"))
	if OS.has_environment("TUG"):
		Treasure.tug = float(OS.get_environment("TUG"))
	if OS.has_environment("REACH"):
		RescueBeam.reach = float(OS.get_environment("REACH"))
	if OS.has_environment("MIDDLE"):
		Pile.treasure_in_middle = OS.get_environment("MIDDLE") == "1"
	for number: int in int(OS.get_environment("RUNS")):
		Game.pile_seed = int(OS.get_environment("SEED")) * 100 + number + 1
		seed(Game.pile_seed)
		var game: Game = (load("res://game/play/game.tscn") as PackedScene).instantiate()
		root.add_child(game)
		var frames: int = 0
		while game.state != Game.State.OVER and frames < _FRAME_LIMIT:
			frames += 1
			if game.state == Game.State.READY:
				_play(game, player)
			await physics_frame
		var low: bool = Game.with_treasure and game.pile.balls().size() == 2 \
			and game.pile.balls().all(func(ball: Core) -> bool: return _is_at_hatch(ball.position))
		print("R|%d|%d|%s|%d|%d|%d|%d" % [
			int(game.run.won), int(game.run.treasure_saved), game.left[0] if game.left else "none",
			Game.TAPS - game.run.taps_left, int(low), int(game.state != Game.State.OVER), int("flushed" in game.left)
		])
		game.free()
	quit()


## Picks the group that pulls the treasure hardest towards its beam and least downwards.
func _pull_to_beam(game: Game) -> Array:
	var best: float = -INF
	var choice: Array = []
	for group: Array in game.groups:
		var pull: Vector3 = Pull.on_core(game.pile.treasure.position, game.pile.places(group))
		var score: float = pull.x * signf(game.pile.beam.position.x) + 0.5 * minf(pull.y, 0.0)
		if score > best:
			best = score
			choice = group
	return choice


func _is_at_hatch(at: Vector3) -> bool:
	return Rescue.is_low(at) and maxf(absf(at.x), absf(at.z)) < Hold.HATCH_HALF


func _play(game: Game, player: String) -> void:
	if player == "core" and game.run.won:
		game.leave()
	elif player == "random":
		game.tap(game.groups.pick_random())
	elif player == "lowest":
		var best: Array = game.groups[0]
		for group: Array in game.groups:
			if Pull.middle(game.pile.places(group)).y < Pull.middle(game.pile.places(best)).y:
				best = group
		game.tap(best)
	else:
		var wants_treasure: bool = game.pile.treasure in game.pile.balls() and (player == "treasure" or game.run.won)
		game.tap(_pull_to_beam(game) if wants_treasure \
			else _aim(game, game.pile.core, Vector3(0, -0.5, 0)))


## Picks the group closest to the path from a core or treasure to its way out.
func _aim(game: Game, ball: Core, to: Vector3) -> Array:
	var from: Vector3 = ball.position
	var best: float = INF
	var choice: Array = []
	for group: Array in game.groups:
		var near: float = INF
		for body: JunkBody in game.pile.pick(group):
			var on: Vector3 = Geometry3D.get_closest_point_to_segment(body.position, from, to)
			var above: float = 0.8 if body.position.y > from.y else 0.0
			near = minf(near, on.distance_to(body.position) + 0.35 * from.distance_to(on) + above)
		near -= 0.05 * group.size()
		if near < best:
			best = near
			choice = group
	return choice
