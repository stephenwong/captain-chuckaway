extends SceneTree
## Plays practice piles by itself to check balance. Use simulate.sh to run many at once.
## SMART=1 aims under the core, SMART=0 taps at random. SEED and RUNS pick the piles.


func _init() -> void:
	var smart: bool = OS.get_environment("SMART") == "1"
	for number: int in int(OS.get_environment("RUNS")):
		Game.pile_seed = int(OS.get_environment("SEED")) * 100 + number + 1
		seed(Game.pile_seed)
		var game: Game = (load("res://game/game.tscn") as PackedScene).instantiate()
		root.add_child(game)
		while game.state != Game.State.OVER:
			if game.state == Game.State.READY:
				var group: Array = _aim(game) if smart else game.groups.pick_random()
				game.tap(group)
			await physics_frame
		print("R|%d|%d|%d" % [int(game.run.won), Game.TAPS - game.run.taps_left, game.run.best_chain])
		game.free()
	quit()


## Picks the group closest to the path from the core down to the hatch.
func _aim(game: Game) -> Array:
	var from: Vector3 = game.pile.core.position
	var to := Vector3(0, -0.5, 0)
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
