class_name ShipSpace
extends RefCounted
## The space behind the ship: its light, and the clouds behind the stars.

## From the darkest to the brightest part of the clouds in space.
const _SPACE: Array[Color] = [Color("0b0a26"), Color("16134a"), Color("33267f"), Color("7a4fc0")]
const _SPACE_Z: float = -1500.0


## The stars and planets are the same as everywhere else, but the light is the crew's own.
static func make(ship: Node3D, camera: Camera3D, backdrop: Backdrop) -> void:
	for lamp: DirectionalLight3D in backdrop.find_children("*", "DirectionalLight3D", true, false):
		lamp.hide()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = _SPACE[0]
	# Without this, the pictures of the rooms would not keep their colours.
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	air.sky = CrewLights.sky()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.ambient_light_energy = 0.55
	camera.environment = air
	# Turned so that the planet with the ring hangs below the ship.
	backdrop.quaternion = Quaternion(Vector3(-0.63, -0.21, -0.72).normalized(), Vector3(-2.5, -10.4, -16).normalized())
	_add_clouds(ship)


## A soft picture of clouds behind the stars, because this camera does not draw the backdrop's sky.
static func _add_clouds(ship: Node3D) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.006
	noise.fractal_octaves = 4
	var paint := Gradient.new()
	paint.offsets = [0.2, 0.5, 0.75, 1.0] as PackedFloat32Array
	paint.colors = PackedColorArray(_SPACE)
	var clouds := NoiseTexture2D.new()
	clouds.width = 256
	clouds.height = 256
	clouds.noise = noise
	clouds.color_ramp = paint
	var look: StandardMaterial3D = Looks.glow(Color.WHITE)
	look.albedo_texture = clouds
	var there: Rect2 = ShipView.pushed_back(Rect2(-13, -12, 26, 26), _SPACE_Z)
	var sheet := QuadMesh.new()
	sheet.size = there.size
	Looks.show(ship, sheet, look).position = Vector3(there.get_center().x, there.get_center().y, _SPACE_Z)
