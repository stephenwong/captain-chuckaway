class_name Balance
extends RefCounted
## Judges whether a piece is balanced, from the points that hold it and its centre of mass.

## The centre must be at least this far inside the supported area, in metres.
const SAFE_MARGIN: float = 0.05


static func is_off_balance(support: PackedVector2Array, centre: Vector2) -> bool:
	return margin(support, centre) < SAFE_MARGIN


## Distance from the centre to the edge of the supported area. Negative means outside it.
static func margin(support: PackedVector2Array, centre: Vector2) -> float:
	if support.is_empty():
		return -INF
	var nearest: float = centre.distance_to(pivot(support, centre))
	var hull: PackedVector2Array = Geometry2D.convex_hull(support)
	return nearest if Geometry2D.is_point_in_polygon(centre, hull) else -nearest


## The spot on the edge of the supported area that the piece would tip around.
static func pivot(support: PackedVector2Array, centre: Vector2) -> Vector2:
	var hull: PackedVector2Array = Geometry2D.convex_hull(support)
	var best: Vector2 = hull[0]
	for i: int in hull.size():
		var next: Vector2 = hull[(i + 1) % hull.size()]
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(centre, hull[i], next)
		if centre.distance_to(spot) < centre.distance_to(best):
			best = spot
	return best
