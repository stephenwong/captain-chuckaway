class_name HoldLook
extends Node3D
## How the hold looks: metal floor, walls that turn to glass in front of you, and the lit hatch.
## Nothing here can be bumped into.

const _CHUTE_TOP: float = -0.08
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
	_add_model(WorldParts.mesh("base", HoldMeshes.base), _metal)
	_add_ramps()


func _add_ramps() -> void:
	var paint: ShaderMaterial = WorldParts.paint("ramp")
	_glow_with(paint)
	_add_model(WorldParts.mesh("ramps", HoldMeshes.ramps), paint)


## One wall. Every wall is the same shape, built facing right and then turned into place.
func _add_wall(side: int) -> void:
	var turn := Basis(Vector3.UP, side * PI / 2.0)
	var metal: MeshInstance3D = _add_model(WorldParts.mesh("wall", HoldMeshes.wall), _fading)
	metal.basis = turn
	var kick: MeshInstance3D = _add_model(WorldParts.mesh("kick", HoldMeshes.kick), _fading)
	kick.basis = turn
	var glass: MeshInstance3D = _add_model(HoldMeshes.pane(Vector2(4.06, 6.1)), WorldParts.paint("glass"))
	glass.transform = Transform3D(turn, turn * Vector3(2.03, 3.05, 0))
	_walls.append({"facing": turn * Vector3.RIGHT, "metal": metal, "glass": glass, "kick": kick})


## The corner post between this wall and the next.
func _add_post(side: int) -> void:
	var post: MeshInstance3D = _add_model(WorldParts.mesh("post", HoldMeshes.post), _fading)
	post.basis = Basis(Vector3.UP, side * PI / 2.0)
	_posts.append(post)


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
	_add_model(WorldParts.mesh("ring", HoldMeshes.ring), lamp)
	var veil: ShaderMaterial = WorldParts.paint("curtain_light", 1)
	_glow_with(veil)
	var pane: ArrayMesh = HoldMeshes.pane(Vector2(Hold.HATCH_HALF * 2.0, _VEIL_TALL))
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		_add_model(pane, veil).transform = Transform3D(turn, turn * Vector3(Hold.HATCH_HALF, _VEIL_TALL / 2.0, 0))
	_light.light_color = HoldMeshes.CYAN
	_light.omni_range = 2.8
	_light.light_specular = 0.2
	_light.position.y = 0.4
	add_child(_light)


func _add_chute() -> void:
	_add_model(WorldParts.mesh("collars", HoldMeshes.collars), _metal)
	var tube: ShaderMaterial = WorldParts.paint("chute")
	var pane: ArrayMesh = HoldMeshes.pane(Vector2(1.8, _CHUTE_TOP - HoldMeshes.CHUTE_END))
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var wall: MeshInstance3D = _add_model(pane, tube)
		wall.transform = Transform3D(turn, turn * Vector3(0.9, (_CHUTE_TOP + HoldMeshes.CHUTE_END) / 2.0, 0))
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 2.0
	cone.height = HoldMeshes.CHUTE_END - _BEAM_END
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 40
	cone.rings = 6
	var beam: ShaderMaterial = WorldParts.paint("beam")
	_add_model(cone, beam, Vector3(0, (HoldMeshes.CHUTE_END + _BEAM_END) / 2.0, 0))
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


func _glow_with(paint: ShaderMaterial) -> void:
	_glow.append(paint)


func _add_model(mesh: Mesh, paint: Material, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	# No shadows: the walls would hide the pile from the sun, and the rest has nothing below it to shade.
	var model: MeshInstance3D = Looks.show(self, mesh, paint)
	model.position = at
	return model
