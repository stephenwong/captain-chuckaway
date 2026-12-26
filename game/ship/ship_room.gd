class_name ShipRoom
extends Node3D
## One room of the ship, or its hull: a flat picture that lights up as the cores come home.
## A room with moving extras has a script of its own in game/ship/rooms, which extends this one.

const HULL: StringName = &"hull"
const _FOLDER: String = "res://game/ship/"
const _CARD: Shader = preload("res://game/ship/card.gdshader")
const _FRAME: Shader = preload("res://game/ship/frame.gdshader")
const _FONT: Font = preload("res://game/fonts/lilita-one.ttf")
const _BACK_Z: float = -1.6
const _FRONT_Z: float = -0.02
## Drawn after everything solid, from the back to the front.
const _BACK_ORDER: int = -5
const _FRONT_ORDER: int = 1
const _HULL_ORDER: int = 2
## How brightly the crew are lit in a room at each level.
const _LAMP: Array[float] = [0.0, 0.85, 1.0]
## A plain card, and the things in front of the crew, have only one picture for every level.
const _PLAIN_LIGHT: Array[float] = [0.14, 0.55, 1.0]
const _FRAME_LIGHT: Array[float] = [0.35, 1.0]
const _FRONT_LIGHT: Array[float] = [0.2, 0.9, 1.0]
## How much one missing picture brightens the one shown in its place.
const _LIFT: float = 0.7
const _CHANGE_TIME: float = 0.55
const _PLAIN: Dictionary[StringName, Array] = {
	&"bridge": ["Bridge", Color("3f74dd")],
	&"lounge": ["Lounge", Color("a8488f")],
	&"bathroom": ["Bathroom", Color("35a09c")],
	&"engine": ["Engine room", Color("5a63b8")],
	&"office": ["Claims office", Color("4f8a5c")],
}
const _FLOOR := Color("a9683c")

var room: StringName
## How well lit this room is now, from 0 to 1. It flickers along with the picture.
var light: float = 0.0

var _level: int = -1
var _pictures: Dictionary[int, Texture2D] = {}
var _back := ShaderMaterial.new()
## Things in front of the crew, or null for none.
var _front: ShaderMaterial
var _front_picture: Texture2D
var _name: Label3D
var _lamp := Vector2.ZERO
var _change: Tween


static func create(which: StringName) -> ShipRoom:
	var extras: String = "%srooms/%s.gd" % [_FOLDER, which]
	var fresh: ShipRoom = (load(extras) as GDScript).new() if ResourceLoader.exists(extras) else ShipRoom.new()
	var found: Dictionary[int, Texture2D] = {}
	for level: int in 3:
		var picture: Texture2D = _find("%s_%d" % [which, level])
		if picture != null:
			found[level] = picture
	fresh.furnish(which, found, _find("%s_front" % which))
	return fresh


## Which picture to show for a level (x, or -1 for none), and how many levels short of it that is (y).
static func pick(level: int, existing: Array) -> Vector2i:
	for lower: int in range(level, -1, -1):
		if lower in existing:
			return Vector2i(lower, level - lower)
	return Vector2i(-1, level)


## Shows this room as it is with so many cores home. Moving extras override this, and call it too.
func show_count(count: int) -> void:
	var level: int = Story.room_level(room, count)
	# The last step of the hull is its engine, which has a glow of its own.
	_show_level(mini(level, 1) if room == HULL else level)


func furnish(which: StringName, pictures: Dictionary[int, Texture2D], front: Texture2D = null) -> void:
	room = which
	_pictures = pictures
	if room == HULL:
		_add_card(_back, ShipView.HULL, 0.0, _HULL_ORDER)
		if pictures.is_empty():
			_back.shader = _FRAME
			_back.set_shader_parameter(&"rooms", ShipView.ROOMS.values().map(func(place: Rect2) -> Vector4:
				return Vector4(place.position.x, place.position.y, place.size.x, place.size.y)))
		return
	var place: Rect2 = ShipView.ROOMS[room]
	_add_card(_back, place, _BACK_Z, _BACK_ORDER)
	if front != null:
		_front = ShaderMaterial.new()
		_front_picture = front
		_add_card(_front, place, _FRONT_Z, _FRONT_ORDER)
	if pictures.is_empty():
		_name = _make_name(place)


func _show_level(level: int) -> void:
	if level == _level:
		return
	var old: int = level if _level < 0 else _level
	_paint(_back, _back_look(old), _back_look(level))
	if _front != null:
		_paint(_front, [_front_picture, _FRONT_LIGHT[old]], [_front_picture, _FRONT_LIGHT[level]])
	_lamp = Vector2(_LAMP[old], _LAMP[level])
	if _change != null:
		_change.kill()
	_set_fade(1.0 if level == old else 0.0)
	if level != old:
		_change = create_tween()
		_change.tween_method(_flicker_on if level > old else _set_fade, 0.0, 1.0, _CHANGE_TIME)
	_level = level


## A lamp that comes on flickers first.
func _flicker_on(part: float) -> void:
	_set_fade(minf(part * 8.0, 1.0) * lerpf(0.5 + 0.5 * sin(part * 34.0), 1.0, part * part))


func _set_fade(amount: float) -> void:
	light = lerpf(_lamp.x, _lamp.y, amount)
	_back.set_shader_parameter(&"fade", amount)
	if _front != null:
		_front.set_shader_parameter(&"fade", amount)
	if _name != null:
		_name.modulate = Color("ffe9c4") * Color(Color.WHITE * lerpf(0.55, 1.0, light), 1.0)


## The picture for a level, and how bright to make it.
func _back_look(level: int) -> Array:
	var choice: Vector2i = pick(level, _pictures.keys())
	if choice.x >= 0:
		return [_pictures[choice.x], 1.0 + _LIFT * choice.y]
	return [null, _FRAME_LIGHT[level]] if room == HULL else [_plain_picture(), _PLAIN_LIGHT[level]]


func _paint(card: ShaderMaterial, old: Array, fresh: Array) -> void:
	card.set_shader_parameter(&"before", old[0])
	card.set_shader_parameter(&"light_before", old[1])
	card.set_shader_parameter(&"after", fresh[0])
	card.set_shader_parameter(&"light_after", fresh[1])


func _add_card(paint: ShaderMaterial, place: Rect2, z: float, order: int) -> void:
	var there: Rect2 = ShipView.pushed_back(place, z)
	paint.shader = _CARD
	paint.render_priority = order
	var square := QuadMesh.new()
	square.size = there.size
	# The corners are in the ship's own metres, which the plain hull needs.
	square.center_offset = Vector3(there.get_center().x, there.get_center().y, 0.0)
	var card := MeshInstance3D.new()
	card.mesh = square
	card.material_override = paint
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.position.z = z
	add_child(card)


## A wall and a floor in one colour each, until the real picture exists.
func _plain_picture() -> Texture2D:
	var place: Rect2 = ShipView.ROOMS[room]
	var far_floor: float = ShipView.EYE.y + (place.position.y - ShipView.EYE.y) * ShipView.EYE.z / (ShipView.EYE.z - _BACK_Z)
	var line: float = 1.0 - (far_floor - place.position.y) / place.size.y
	var wall: Color = _PLAIN[room][1]
	var paint := Gradient.new()
	paint.offsets = [0.0, line - 0.012, line, line + 0.012, 1.0] as PackedFloat32Array
	paint.colors = [wall, wall.darkened(0.25), Color("ffe9c4"), _FLOOR.darkened(0.3), _FLOOR] as PackedColorArray
	var picture := GradientTexture2D.new()
	picture.gradient = paint
	picture.width = 4
	picture.height = 256
	picture.fill_to = Vector2(0, 1)
	return picture


func _make_name(place: Rect2) -> Label3D:
	var words := Label3D.new()
	words.text = _PLAIN[room][0]
	words.font = _FONT
	words.font_size = 64
	words.outline_size = 16
	words.outline_modulate = Color("131a33")
	words.pixel_size = 0.0035
	words.render_priority = _FRONT_ORDER
	words.outline_render_priority = _FRONT_ORDER - 1
	words.position = Vector3(place.get_center().x, place.position.y + 0.2, _FRONT_Z)
	add_child(words)
	return words


static func _find(picture: String) -> Texture2D:
	var path: String = "%spictures/%s.webp" % [_FOLDER, picture]
	# Only the engine's own check works on the phone, which has just the imported files.
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
