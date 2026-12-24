class_name Fill
extends RefCounted
## Works out how full each layer is by checking a grid of points against solid shapes.

const LAYERS: int = 6
const LAYER_HEIGHT: float = 1.0
const HALF_WIDTH: float = 2.0


## One convex shape: a point is inside when it is behind every plane.
class Solid:
	var planes: Array[Plane]
	var bounds: AABB

	## Height of the underside above a spot on the floor, or INF where there is no shape.
	func underside(x: float, z: float) -> float:
		var low: float = -INF
		var high: float = INF
		for plane: Plane in planes:
			var room: float = plane.d - plane.normal.x * x - plane.normal.z * z
			if absf(plane.normal.y) < 0.0001:
				if room < 0.0:
					return INF
			elif plane.normal.y < 0.0:
				low = maxf(low, room / plane.normal.y)
			else:
				high = minf(high, room / plane.normal.y)
		return low if low <= high else INF


## Returns the filled share of each layer, from 0 to 1, bottom layer first.
static func measure(solids: Array, per_side: int = 16, per_layer: int = 4) -> Array[float]:
	var step := Vector3(2.0 * HALF_WIDTH / per_side, LAYER_HEIGHT / per_layer, 2.0 * HALF_WIDTH / per_side)
	var origin: Vector3 = Vector3(-HALF_WIDTH, 0, -HALF_WIDTH) + step / 2.0
	var last := Vector3i(per_side - 1, per_layer * LAYERS - 1, per_side - 1)
	var points_per_layer: int = per_side * per_side * per_layer
	var taken := PackedByteArray()
	taken.resize(points_per_layer * LAYERS)
	var counts: Array[int] = []
	counts.resize(LAYERS)
	for solid: Solid in solids:
		# Only visit grid points inside the shape's bounding box.
		var low: Vector3i = Vector3i(((solid.bounds.position - origin) / step).ceil()).max(Vector3i.ZERO)
		var high: Vector3i = Vector3i(((solid.bounds.end - origin) / step).floor()).min(last)
		for y: int in range(low.y, high.y + 1):
			for z: int in range(low.z, high.z + 1):
				for x: int in range(low.x, high.x + 1):
					var index: int = (y * per_side + z) * per_side + x
					if taken[index] == 0 and _is_inside(origin + Vector3(x, y, z) * step, solid.planes):
						taken[index] = 1
						@warning_ignore("integer_division")
						counts[y / per_layer] += 1
	var fills: Array[float] = []
	for count: int in counts:
		fills.append(float(count) / points_per_layer)
	return fills


static func _is_inside(point: Vector3, planes: Array[Plane]) -> bool:
	for plane: Plane in planes:
		if plane.is_point_over(point):
			return false
	return true
