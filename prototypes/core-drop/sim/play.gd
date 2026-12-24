extends SceneTree
## Plays games by itself to check balance. Settings come from environment variables:
## SMART=1 aims under the core, SMART=0 taps at random. SEED and RUNS pick the piles.
func _init() -> void:
	var smart: bool = OS.get_environment("SMART") == "1"
	for key: String in ["taps_allowed", "chain_group", "layers", "pull", "pull_reach", "core_mass", "slope", "core_lift"]:
		if OS.has_environment(key):
			var number: float = float(OS.get_environment(key))
			(load("res://core_game.gd") as GDScript).set(key, int(number) if key in ["taps_allowed", "chain_group", "layers"] else number)
	for run: int in int(OS.get_environment("RUNS")):
		CoreGame.pile_seed = int(OS.get_environment("SEED")) * 100 + run + 1
		seed(CoreGame.pile_seed)
		var game: CoreGame = load("res://core.tscn").instantiate()
		root.add_child(game)
		var used: int = 0
		while game.state != CoreGame.State.OVER:
			if game.state == CoreGame.State.READY:
				var before: Vector3 = game.core.position
				game.tap(_aim(game) if smart else game.groups.pick_random())
				used += 1
				while game.state not in [CoreGame.State.READY, CoreGame.State.OVER]:
					await physics_frame
				var after: Vector3 = game.core.position
				print("T|%.2f|%.2f|%.2f|%d" % [before.y, 0.0 if game.won else after.y, before.distance_to(after), int(game.won)])
			else:
				await physics_frame
		print("R|%d|%d|%d" % [int(game.won), used, game.best_chain])
		game.free()
	quit()


## Picks the group closest to the path from the core down to the hatch.
func _aim(game: CoreGame) -> Array:
	var from: Vector3 = game.core.position
	var to := Vector3(0, -0.5, 0)
	var best: float = INF
	var pick: Array = []
	for group: Array in game.groups:
		var near: float = INF
		for piece: Piece in group:
			var on: Vector3 = Geometry3D.get_closest_point_to_segment(piece.position, from, to)
			near = minf(near, on.distance_to(piece.position) + 0.35 * from.distance_to(on) + (0.8 if piece.position.y > from.y else 0.0))
		near -= 0.05 * group.size()
		if near < best:
			best = near
			pick = group
	return pick
