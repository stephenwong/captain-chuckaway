class_name MovingRoom
extends ShipRoom
## A room with a little movement painted over its picture, once everything in the room is on.
## All of it is one flat mesh, so it costs one draw. It needs every picture of the room to exist.

## The pictures' pixels to a metre.
const _ROOM_PIXELS: float = 360.0
const _HULL_PIXELS: float = 300.0

var _mover: MeshInstance3D
var _motion: ShaderMaterial


func furnish(which: StringName, pictures: Dictionary[int, Texture2D], front: Texture2D = null) -> void:
	super(which, pictures, front)
	if pictures.size() == (2 if room == HULL else 3):
		_add_motion()


## Each room paints its own movement here, with _paint_over().
func _add_motion() -> void:
	pass


## Comes and goes with the last of the room's lights, flicker and all.
func _set_fade(amount: float) -> void:
	super(amount)
	_show_motion(clampf(inverse_lerp(_LAMP[1], _LAMP[2], light), 0.0, 1.0))


func _show_motion(amount: float) -> void:
	if _mover != null:
		# A lamp's brightness is stored a little off, so off is not quite 0.
		_mover.visible = amount > 0.001
		_motion.set_shader_parameter(&"amount", amount)


## Paints over these parts of the picture, measured in its own pixels from the top left.
## In the shader, UV is the place in the picture, UV2 runs from -1 to 1 across the part,
## and COLOR.r counts the parts.
func _paint_over(shader: Shader, parts: Array[Rect2]) -> void:
	var is_hull: bool = room == HULL
	var z: float = 0.03 if is_hull else _BACK_Z
	var card: Rect2 = ShipView.pushed_back(ShipView.HULL if is_hull else ShipView.ROOMS[room], z)
	var whole: Vector2 = (ShipView.HULL.size * _HULL_PIXELS) if is_hull else (ShipView.ROOMS[room].size * _ROOM_PIXELS)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in parts.size():
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var at: Vector2 = (parts[i].position + parts[i].size * corner) / whole
			tool.set_color(Color8(i, 0, 0))
			tool.set_uv(at)
			tool.set_uv2(corner * 2.0 - Vector2.ONE)
			tool.add_vertex(Vector3(card.position.x + card.size.x * at.x, card.end.y - card.size.y * at.y, 0))
	_motion = ShaderMaterial.new()
	_motion.shader = shader
	_motion.render_priority = _HULL_ORDER + 2 if is_hull else _BACK_ORDER + 1
	_motion.set_shader_parameter(&"whole", whole)
	_motion.set_shader_parameter(&"lit", _pictures[_pictures.size() - 1])
	_motion.set_shader_parameter(&"unlit", _pictures[_pictures.size() - 2])
	_mover = MeshInstance3D.new()
	_mover.mesh = tool.commit()
	_mover.material_override = _motion
	_mover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mover.position.z = z
	_mover.visible = false
	add_child(_mover)
