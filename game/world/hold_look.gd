class_name HoldLook
extends Node3D
## How the hold looks: metal floor, walls that turn to glass in front of you, and the lit hatch.
## Nothing here can be bumped into.

const _METAL := Color("38427f")
const _METAL_DARK := Color("262d5e")
const _METAL_DEEP := Color("151938")
const _LAMP := Color("9db4ff")
const _CYAN := Color("4ff5e6")
const _PANEL := Color("20264f")
const _OUTER: float = 2.2
const _CHUTE_TOP: float = -0.08
const _CHUTE_END: float = -2.0
const _BEAM_END: float = -9.0
const _VEIL_TALL: float = 1.1
## How solid the low plates in front of the slopes stay when seen from the side, and from above.
const _KICK_LOW: float = 0.2
const _KICK_HIGH: float = 0.9
const _DOOR_HALF := Vector2(0.86, 1.62)

## The side parts: which way each one faces, and the models that fade together.
var _walls: Array[Dictionary] = []
var _posts: Array[MeshInstance3D] = []
var _glow: Array[ShaderMaterial] = []
var _shafts: Array[ShaderMaterial] = []
var _light := OmniLight3D.new()
var _festive: FestiveLights
var _near: float = 0.0
var _shown_near: float = 0.0
var _flow: float = 0.0
var _burst: float = 0.0
var _passing: Tween

@onready var _metal: ShaderMaterial = WorldParts.paint("hull")
@onready var _fading: ShaderMaterial = WorldParts.paint("hull_fade")


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add_base()
	for side: int in 4:
		_add_wall(side)
		_add_post(side)
	_add_hatch()
	_add_chute()
	_add_ship()
	apply_festive()
	_face_camera()


func _process(delta: float) -> void:
	_shown_near = lerpf(_shown_near, _near, 1.0 - exp(-6.0 * delta))
	_flow += delta * (1.0 + 2.2 * _shown_near)
	for paint: ShaderMaterial in _glow:
		paint.set_shader_parameter(&"flow", _flow)
		paint.set_shader_parameter(&"near", _shown_near)
	_light.light_energy = 1.1 + 1.6 * _shown_near + 5.0 * _burst
	_face_camera()


## From 0 to 1 as the core comes down to the hatch.
func set_core_near(amount: float) -> void:
	_near = clampf(amount, 0.0, 1.0)


## A burst of light that runs down the chute to the ship.
func core_passed() -> void:
	if _passing != null:
		_passing.kill()
	_passing = create_tween()
	_passing.tween_method(_show_burst, 0.0, 1.0, 0.9)


## Puts the Christmas lights up or takes them down, to match the setting.
func apply_festive() -> void:
	if Settings.festive_on and _festive == null:
		_festive = FestiveLights.new()
		add_child(_festive)
	if _festive != null:
		_festive.visible = Settings.festive_on


## Cuts a docking door in the left or right wall for the rescue pod. A side of 0 closes it.
func open_door(side: int, height: float) -> void:
	for wall: Dictionary in _walls:
		var facing: Vector3 = wall.facing
		var is_here: bool = side != 0 and is_equal_approx(facing.x, side)
		var door := Vector4(0.0, height, _DOOR_HALF.x, _DOOR_HALF.y) if is_here else Vector4.ZERO
		(wall.metal as MeshInstance3D).set_instance_shader_parameter(&"door", door)


func _show_burst(along: float) -> void:
	_burst = pow(1.0 - along, 2.0)
	for paint: ShaderMaterial in _glow:
		paint.set_shader_parameter(&"burst", _burst)
	_shafts[0].set_shader_parameter(&"burst_at", lerpf(-0.2, 3.6, along))
	_shafts[1].set_shader_parameter(&"burst_at", lerpf(-0.5, 1.6, along))


## Walls between you and the pile turn to glass. The ones behind it stay solid.
func _face_camera() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var seat: Vector3 = to_local(camera.global_position)
	# From low down the plates would hide the bottom of the pile, so they clear as well.
	var kick: float = lerpf(_KICK_LOW, _KICK_HIGH, smoothstep(0.25, 0.42, seat.normalized().y))
	var solid: Array[float] = []
	for wall: Dictionary in _walls:
		var outside: float = seat.dot(wall.facing as Vector3) - Hold.HALF_WIDTH
		var amount: float = 1.0 - smoothstep(-2.6, 0.6, outside)
		solid.append(amount)
		_set_solid(wall.metal as MeshInstance3D, amount)
		_set_solid(wall.kick as MeshInstance3D, lerpf(kick, 1.0, amount))
		(wall.glass as MeshInstance3D).set_instance_shader_parameter(&"clear", 1.0 - amount)
	for i: int in _posts.size():
		_set_solid(_posts[i], maxf(solid[i], solid[(i + 1) % 4]))


func _set_solid(model: MeshInstance3D, amount: float) -> void:
	model.visible = amount > 0.01
	model.set_instance_shader_parameter(&"solid", amount)


func _add_base() -> void:
	_add_model(WorldParts.mesh("base", _build_base), _metal)
	_add_ramps()


func _build_base() -> Mesh:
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


func _add_ramps() -> void:
	var paint: ShaderMaterial = WorldParts.paint("ramp")
	_glow_with(paint)
	_add_model(WorldParts.mesh("ramps", _build_ramps), paint)


func _build_ramps() -> Mesh:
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


## One wall. Every wall is the same shape, built facing right and then turned into place.
func _add_wall(side: int) -> void:
	var turn := Basis(Vector3.UP, side * PI / 2.0)
	var metal: MeshInstance3D = _add_model(WorldParts.mesh("wall", _build_wall), _fading)
	metal.basis = turn
	var kick: MeshInstance3D = _add_model(WorldParts.mesh("kick", _build_kick), _fading)
	kick.basis = turn
	var glass: MeshInstance3D = _add_model(_pane(Vector2(4.06, 6.1)), WorldParts.paint("glass"))
	glass.transform = Transform3D(turn, turn * Vector3(2.03, 3.05, 0))
	_walls.append({"facing": turn * Vector3.RIGHT, "metal": metal, "glass": glass, "kick": kick})


func _build_wall() -> Mesh:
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
func _build_kick() -> Mesh:
	var hull := HullMesh.new()
	hull.add_box(Vector3(0.04, Hold.SLOPE, 4.1), Vector3(2.03, Hold.SLOPE / 2.0, 0), 0.01, _METAL_DEEP)
	for across: float in [-1.36, 0.0, 1.36]:
		hull.add_box(Vector3(0.06, 0.56, 1.28), Vector3(2.07, 0.34, across), 0.028, _METAL_DARK)
	return hull.commit()


## The corner post between this wall and the next.
func _add_post(side: int) -> void:
	var post: MeshInstance3D = _add_model(WorldParts.mesh("post", _build_post), _fading)
	post.basis = Basis(Vector3.UP, side * PI / 2.0)
	_posts.append(post)


func _build_post() -> Mesh:
	var hull := HullMesh.new()
	hull.add_box(Vector3(0.22, 6.4, 0.22), Vector3(2.11, 3.1, -2.11), 0.09, _METAL)
	hull.add_box(Vector3(0.15, 0.1, 0.15), Vector3(2.11, 6.33, -2.11), 0.04, _LAMP, 1.0)
	for height: float in [0.35, 5.55]:
		hull.add_box(Vector3(0.27, 0.18, 0.27), Vector3(2.11, height, -2.11), 0.06, _METAL_DARK)
	return hull.commit()


func _add_hatch() -> void:
	var size: float = 2.0
	var field: ShaderMaterial = WorldParts.paint("hatch")
	_glow_with(field)
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * size
	_add_model(flat, field, Vector3(0, -0.02, 0))
	var through: ShaderMaterial = WorldParts.paint("hatch_through", 1)
	_glow_with(through)
	_add_model(flat, through, Vector3(0, 0.01, 0))
	var lamp: ShaderMaterial = WorldParts.paint("hull")
	lamp.set_shader_parameter(&"lamp_power", 1.9)
	_add_model(WorldParts.mesh("ring", _build_ring), lamp)
	var veil: ShaderMaterial = WorldParts.paint("curtain_light", 1)
	_glow_with(veil)
	var pane: ArrayMesh = _pane(Vector2(Hold.HATCH_HALF * 2.0, _VEIL_TALL))
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		_add_model(pane, veil).transform = Transform3D(turn, turn * Vector3(Hold.HATCH_HALF, _VEIL_TALL / 2.0, 0))
	_light.light_color = _CYAN
	_light.omni_range = 2.8
	_light.light_specular = 0.2
	_light.position.y = 0.4
	add_child(_light)


func _build_ring() -> Mesh:
	var hull := HullMesh.new()
	hull.add_frame(Hold.HATCH_HALF, 0.055, 0.06, 0.02, _CYAN, 1.0)
	return hull.commit()


func _build_collars() -> Mesh:
	var hull := HullMesh.new()
	hull.add_frame(0.93, 0.16, 0.16, -1.2, _METAL_DARK)
	hull.add_frame(0.93, 0.2, 0.24, _CHUTE_END, _METAL)
	hull.add_frame(0.9, 0.05, 0.05, _CHUTE_END - 0.13, _CYAN, 1.0)
	return hull.commit()


func _add_chute() -> void:
	_add_model(WorldParts.mesh("collars", _build_collars), _metal)
	var tube: ShaderMaterial = WorldParts.paint("chute")
	var pane: ArrayMesh = _pane(Vector2(1.8, _CHUTE_TOP - _CHUTE_END))
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var wall: MeshInstance3D = _add_model(pane, tube)
		wall.transform = Transform3D(turn, turn * Vector3(0.9, (_CHUTE_TOP + _CHUTE_END) / 2.0, 0))
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 2.0
	cone.height = _CHUTE_END - _BEAM_END
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 40
	cone.rings = 6
	var beam: ShaderMaterial = WorldParts.paint("beam")
	_add_model(cone, beam, Vector3(0, (_CHUTE_END + _BEAM_END) / 2.0, 0))
	for shaft: ShaderMaterial in [tube, beam]:
		_shafts.append(shaft)
		_glow_with(shaft)


## The salvage ship waiting underneath, just in sight at the bottom of the screen.
func _add_ship() -> void:
	var roof := SphereMesh.new()
	roof.radius = 6.4
	roof.is_hemisphere = true
	roof.height = 1.3
	roof.radial_segments = 48
	roof.rings = 10
	var paint: ShaderMaterial = WorldParts.paint("ship", -3)
	_glow_with(paint)
	_add_model(roof, paint, Vector3(0, -7.4, 0))


## A flat pane facing right, with its size kept in the second texture place for the shaders.
func _pane(size: Vector2) -> ArrayMesh:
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


func _glow_with(paint: ShaderMaterial) -> void:
	_glow.append(paint)


func _add_model(mesh: Mesh, paint: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = paint
	model.position = at
	# The walls would hide the pile from the sun, and the rest has nothing below it to shade.
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	return model
