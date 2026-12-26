class_name CrewLights
extends Node3D
## The crew's lights, copied from their portraits as closely as the phone allows.
## Put this at the ship's own origin, because each lamp hangs by the place where someone stands.

## Where each of the crew stands on the ship.
const PLACES: Dictionary[StringName, Vector3] = {
	&"captain": Vector3(0.5, 4.6, -0.8), &"pip": Vector3(-0.9, 0.0, -0.8), &"clause": Vector3(1.75, 0.0, -0.8),
}
## From someone's feet to their lamp: in front of them, up high and to their right.
const _LAMP_AT := Vector3(-1.05, 2.0, 1.8)
const _LAMP_COLOUR := Color("ffebd4")
const _LAMP_ENERGY: float = 1.85
## Short enough that Pip's lamp cannot reach Clause, who may still be in the dark.
const _LAMP_REACH: float = 3.6
## The sky is tiny, because gold and silver blur what they reflect.
const _SKY_SIZE := Vector2i(64, 32)

static var _sky: Sky

var _lamps: Dictionary[StringName, OmniLight3D] = {}


func _init() -> void:
	# These two never change, so everyone can be seen in the dark. The first one shapes the faces.
	_add_sun(Vector3(-1.5, 3.0, 5.0), Color("8ea2ff"), 0.3, true)
	_add_sun(Vector3(3.9, 2.2, -3.7), Color("9c8cff"), 0.65, false)
	for who: StringName in PLACES:
		var lamp := OmniLight3D.new()
		lamp.position = PLACES[who] + _LAMP_AT
		lamp.light_color = _LAMP_COLOUR
		lamp.omni_range = _LAMP_REACH
		lamp.omni_attenuation = 0.6
		# Darkness is an energy of 0. Hiding a lamp makes the phone rebuild its shaders.
		lamp.light_energy = 0.0
		add_child(lamp)
		_lamps[who] = lamp


## Lights the room of one of the crew: 0 is dark and 1 is fully lit.
func set_room(who: StringName, amount: float) -> void:
	if _lamps.has(who):
		_lamps[who].light_energy = _LAMP_ENERGY * clampf(amount, 0.0, 1.0)


## The sky for gold and silver to reflect, and for soft light. Nobody sees it.
## It is dark with a few bright glows, because metal only shines when it has both to reflect.
static func sky() -> Sky:
	if _sky != null:
		return _sky
	# These are plain amounts of light, where 1 is white. The phone cuts off anything above 2.
	var picture := Image.create_empty(_SKY_SIZE.x, _SKY_SIZE.y, false, Image.FORMAT_RGBAH)
	for y: int in _SKY_SIZE.y:
		var height: float = _sky_way(0, y).y
		var end := Color(0.28, 0.30, 0.45) if height > 0.0 else Color(0.07, 0.03, 0.05)
		picture.fill_rect(Rect2i(0, y, _SKY_SIZE.x, 1), Color(0.10, 0.08, 0.17).lerp(end, absf(height)))
	# Two warm lamps in front and a glow from the floor.
	_add_glow(picture, Vector3(-0.6, 1.8, 0.9), Color(2.0, 1.65, 1.15), 42.0)
	_add_glow(picture, Vector3(-1.1, 0.9, 1.5), Color(2.0, 1.65, 1.15), 34.0)
	_add_glow(picture, Vector3(0.3, -1.0, 0.9), Color(0.9, 0.42, 0.18), 40.0)
	# Cool light from behind. It only catches the edges, as in the portraits.
	for side: float in [-1.0, 1.0]:
		_add_glow(picture, Vector3(side, 0.3, -1.3), Color(0.35, 1.0, 1.7), 34.0)
	var paint := PanoramaSkyMaterial.new()
	paint.panorama = ImageTexture.create_from_image(picture)
	_sky = Sky.new()
	_sky.sky_material = paint
	_sky.radiance_size = Sky.RADIANCE_SIZE_128
	return _sky


## Paints a round glow into the sky. Its size is in degrees, from its middle to where it ends.
static func _add_glow(picture: Image, from: Vector3, light: Color, size: float) -> void:
	var middle: Vector3 = from.normalized()
	var edge: float = cos(deg_to_rad(size))
	var full: float = cos(deg_to_rad(size * 0.5))
	for y: int in _SKY_SIZE.y:
		for x: int in _SKY_SIZE.x:
			var amount: float = smoothstep(edge, full, _sky_way(x, y).dot(middle))
			if amount > 0.0:
				picture.set_pixel(x, y, picture.get_pixel(x, y).lerp(light, amount))


## The way to look from the middle of the sky to see this dot of its picture.
static func _sky_way(x: int, y: int) -> Vector3:
	var down: float = PI * (y + 0.5) / _SKY_SIZE.y
	return Vector3.UP.rotated(Vector3.LEFT, down).rotated(Vector3.DOWN, TAU * (x + 0.5) / _SKY_SIZE.x)


## From is the side that the light comes from.
func _add_sun(from: Vector3, colour: Color, power: float, has_shadow: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-from)
	sun.light_color = colour
	sun.light_energy = power
	sun.shadow_enabled = has_shadow
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 1.5
	add_child(sun)
