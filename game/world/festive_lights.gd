class_name FestiveLights
extends Node3D
## A string of small warm Christmas lights that hangs in loops along the top of the hold.

const _COLOURS: Array[Color] = [
	Color("ffb45e"), Color("ff5a4d"), Color("ffe0ad"), Color("58d17a"), Color("ffb45e"), Color("6f8dff"),
]
const _PER_SIDE: int = 14
const _LOOPS: float = 2.0
const _DROP: float = 0.13
const _OUT: float = 2.19
const _SWING: float = 0.09
const _HEIGHT: float = 6.16


func _ready() -> void:
	var bulb := SphereMesh.new()
	bulb.radius = 0.048
	bulb.height = 0.13
	bulb.radial_segments = 10
	bulb.rings = 6
	_string_up(bulb, "bulbs")
	# A soft glow hangs around each bulb, in the same places and colours.
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE * 0.42
	_string_up(halo, "bulb_glow")
	_add_wire()


## Hangs one of these at every place along the string.
func _string_up(mesh: PrimitiveMesh, shader: String) -> void:
	mesh.material = WorldParts.paint(shader)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.use_custom_data = true
	crowd.mesh = mesh
	crowd.instance_count = _PER_SIDE * 4
	for i: int in crowd.instance_count:
		var at: Vector3 = _place((i + 0.5) / _PER_SIDE) + Vector3.DOWN * 0.08
		crowd.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		crowd.set_instance_color(i, _COLOURS[i % _COLOURS.size()])
		crowd.set_instance_custom_data(i, Color(float(i) / 7.0, 0, 0, 0))
	var model := MultiMeshInstance3D.new()
	model.multimesh = crowd
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)


func _add_wire() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("1c2a2c")
	paint.roughness = 0.6
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	# One ribbon stands up and one lies flat, so the wire is as thick from above as from the side.
	var wire := ArrayMesh.new()
	for is_flat: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var steps: int = 4 * 32
		for i: int in steps + 1:
			var at: Vector3 = _place(4.0 * i / steps)
			var wide: Vector3 = (at * Vector3(1, 0, 1)).normalized() if is_flat else Vector3.UP
			tool.set_normal(Vector3.UP)
			tool.add_vertex(at + wide * 0.009)
			tool.add_vertex(at - wide * 0.009)
		tool.commit(wire)
	var model := MeshInstance3D.new()
	model.mesh = wire
	model.material_override = paint
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)


## A place on the string. Whole numbers are the corners of the hold.
func _place(along: float) -> Vector3:
	var part: float = fposmod(along, 1.0)
	var sag: float = 4.0 * fposmod(part * _LOOPS, 1.0) * (1.0 - fposmod(part * _LOOPS, 1.0))
	# The ends are tucked into the corner posts, and the loops hang clear of the rail.
	var at := Vector3(_OUT + _SWING * minf(sag * 3.0, 1.0), _HEIGHT - _DROP * sag, lerpf(_OUT, -_OUT, part))
	return Basis(Vector3.UP, floorf(along) * PI / 2.0) * at
