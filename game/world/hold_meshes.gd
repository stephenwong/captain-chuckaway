class_name HoldMeshes
extends RefCounted
## The shapes that the hold is built from. HoldLook puts them in place and paints them.

const CYAN := Color("4ff5e6")
const CHUTE_END: float = -2.0
const _METAL := Color("38427f")
const _METAL_DARK := Color("262d5e")
const _METAL_DEEP := Color("151938")
const _LAMP := Color("9db4ff")
const _PANEL := Color("20264f")
const _OUTER: float = 2.2


static func base() -> Mesh:
	var hull := HullMesh.new()
	var corner: float = _OUTER - 0.98
	var middle: float = _OUTER - corner / 2.0
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			hull.add_box(Vector3(corner - 0.03, 0.42, corner - 0.03), Vector3(x * middle, -0.23, z * middle), 0.09, _METAL)
			hull.add_box(Vector3(0.5, 0.34, 0.5), Vector3(x * 1.84, -0.6, z * 1.84), 0.1, _METAL)
		hull.add_box(Vector3(corner - 0.03, 0.42, 1.93), Vector3(x * middle, -0.23, 0), 0.09, _METAL)
		hull.add_box(Vector3(1.93, 0.42, corner - 0.03), Vector3(0, -0.23, x * middle), 0.09, _METAL)
		# Long lamps set in the outside of the floor.
		hull.add_box(Vector3(0.03, 0.06, 1.5), Vector3(x * (_OUTER - 0.09), -0.6, 0), 0.02, _LAMP, 0.9)
		hull.add_box(Vector3(1.5, 0.06, 0.03), Vector3(0, -0.6, x * (_OUTER - 0.09)), 0.02, _LAMP, 0.9)
	# A slim rail along the top of the slopes, all the way round.
	hull.add_frame(Hold.HALF_WIDTH + 0.01, 0.09, 0.09, Hold.SLOPE + 0.02, _METAL)
	hull.add_frame(0.92, 1.2, 0.3, -0.24, _METAL_DEEP)
	hull.add_frame(0.92, _OUTER - 1.0, 0.24, -0.6, _METAL_DARK)
	return hull.commit()


static func ramps() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope := Vector2(Hold.HALF_WIDTH - Hold.HATCH_HALF, Hold.SLOPE)
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		tool.set_normal(turn * Vector3(0, slope.x, -slope.y).normalized())
		for spot: Vector2 in [
			Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1)
		]:
			var out: float = Hold.HATCH_HALF + slope.x * spot.y
			tool.set_uv(Vector2(spot.x * out, spot.y * slope.length()))
			tool.add_vertex(turn * Vector3(spot.x * out, slope.y * spot.y, out))
	return tool.commit()


static func wall() -> Mesh:
	var hull := HullMesh.new()
	hull.add_box(Vector3(0.05, 5.9, 4.1), Vector3(2.1, 3.0, 0), 0.02, _METAL_DEEP)
	for column: int in 3:
		var across: float = (column - 1) * 1.35
		for row: int in 3:
			hull.add_box(Vector3(0.08, 1.78, 1.25), Vector3(2.04, 1.32 + row * 1.86, across), 0.05, _PANEL)
	for across: float in [-0.675, 0.675]:
		hull.add_box(Vector3(0.03, 4.6, 0.035), Vector3(2.07, 3.2, across), 0.01, _LAMP, 0.55)
	for across: float in [-1.35, 0.0, 1.35]:
		hull.add_box(Vector3(0.09, 5.9, 0.3), Vector3(2.15, 3.0, across), 0.05, _METAL)
	hull.add_box(Vector3(0.24, 0.24, 4.1), Vector3(2.12, 6.06, 0), 0.1, _METAL)
	return hull.commit()


## The low plate that closes off the space under the slope.
static func kick() -> Mesh:
	var hull := HullMesh.new()
	hull.add_box(Vector3(0.04, Hold.SLOPE, 4.1), Vector3(2.03, Hold.SLOPE / 2.0, 0), 0.01, _METAL_DEEP)
	for across: float in [-1.36, 0.0, 1.36]:
		hull.add_box(Vector3(0.06, 0.56, 1.28), Vector3(2.07, 0.34, across), 0.028, _METAL_DARK)
	return hull.commit()


static func post() -> Mesh:
	var hull := HullMesh.new()
	hull.add_box(Vector3(0.22, 6.4, 0.22), Vector3(2.11, 3.1, -2.11), 0.09, _METAL)
	hull.add_box(Vector3(0.15, 0.1, 0.15), Vector3(2.11, 6.33, -2.11), 0.04, _LAMP, 1.0)
	for height: float in [0.35, 5.55]:
		hull.add_box(Vector3(0.27, 0.18, 0.27), Vector3(2.11, height, -2.11), 0.06, _METAL_DARK)
	return hull.commit()


static func ring() -> Mesh:
	var hull := HullMesh.new()
	hull.add_frame(Hold.HATCH_HALF, 0.055, 0.06, 0.02, CYAN, 1.0)
	return hull.commit()


static func collars() -> Mesh:
	var hull := HullMesh.new()
	hull.add_frame(0.93, 0.16, 0.16, -1.2, _METAL_DARK)
	hull.add_frame(0.93, 0.2, 0.24, CHUTE_END, _METAL)
	hull.add_frame(0.9, 0.05, 0.05, CHUTE_END - 0.13, CYAN, 1.0)
	return hull.commit()


## A flat pane facing right, with its size kept in the second texture place for the shaders.
static func pane(size: Vector2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.RIGHT)
	tool.set_uv2(size)
	for spot: Vector2 in [
		Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)
	]:
		tool.set_uv(spot)
		tool.add_vertex(Vector3(0, (0.5 - spot.y) * size.y, (0.5 - spot.x) * size.x))
	return tool.commit()
