class_name Backdrop
extends Node3D
## Everything behind the pile: the sky, the light and flashes, and the far-off scenery. One look for each theme.

## Each place's colours. Sky from darkest to brightest, then the lamps, then the scenery.
const _PLACES: Array[Dictionary] = [
	{
		"deep": Color("0d0c2b"), "middle": Color("2b2470"), "high": Color("5a4cc4"), "accent": Color("b77be8"),
		"key": Color("fff0dd"), "fill": Color("8fa4ff"), "back": Color("a58bff"),
		"planet": Color("5b49b8"), "planet_light": Color("a99cf5"), "moon": Color("8a5fae"),
		"moon_light": Color("e3b4e6"), "air": Color("9fa8ff"), "shift": Vector3(0.1, 0.35, 0.2), "storm": 0.0,
	},
	{
		"deep": Color("06172a"), "middle": Color("0e4058"), "high": Color("2b7c86"), "accent": Color("9fd6b4"),
		"key": Color("fff3e0"), "fill": Color("86b4ff"), "back": Color("6fc4c0"),
		"planet": Color("1f5f78"), "planet_light": Color("86c4b8"), "moon": Color("4a5f8e"),
		"moon_light": Color("b9c8e8"), "air": Color("7fc9d8"), "shift": Vector3(0.62, 0.1, 0.44), "storm": 0.0,
	},
	{
		"deep": Color("1c0f30"), "middle": Color("4c1f49"), "high": Color("96404c"), "accent": Color("e07d63"),
		"key": Color("ffe9cf"), "fill": Color("9a92ff"), "back": Color("ff8f7a"),
		"planet": Color("8a3560"), "planet_light": Color("ffb48e"), "moon": Color("6d4a86"),
		"moon_light": Color("d9a5c4"), "air": Color("ff9d86"), "shift": Vector3(0.3, 0.72, 0.8), "storm": 0.0,
	},
	{
		"deep": Color("1a0a2c"), "middle": Color("511a62"), "high": Color("98307f"), "accent": Color("8d7bff"),
		"key": Color("fff0e6"), "fill": Color("93a0ff"), "back": Color("ff6fc4"),
		"planet": Color("70307f"), "planet_light": Color("d777c0"), "moon": Color("41469a"),
		"moon_light": Color("a5a8f2"), "air": Color("f08be0"), "shift": Vector3(0.85, 0.5, 0.05), "storm": 1.0,
	},
]
const _KEY_ENERGY: float = 1.5
const _FILL_ENERGY: float = 0.2
const _AMBIENT_ENERGY: float = 0.52

## Slow to make, so it is kept for the next scene.
static var _clouds: NoiseTexture3D

var _env := Environment.new()
var _sky: ShaderMaterial = WorldParts.paint("sky")
var _key := DirectionalLight3D.new()
var _fill := DirectionalLight3D.new()
var _back := DirectionalLight3D.new()
var _scenery: SpaceScenery
var _dome := MeshInstance3D.new()
var _dome_paint: ShaderMaterial = WorldParts.paint("flash", -5)
var _fill_colour := Color.WHITE
var _flash_colour := Color.BLACK
## Starts with an unseen black flash, so the phone prepares the effect before it is needed.
var _flash: float = 0.03


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_make_clouds()
	_make_world()
	_make_lights()
	_scenery = SpaceScenery.create(_clouds)
	add_child(_scenery)
	_make_dome()
	apply_festive()
	show_theme(0)
	# Every screen has a backdrop. This runs later in the same frame, once the whole screen is there
	# and the title has read the settings.
	Graphics.apply.call_deferred(get_tree())


func _process(delta: float) -> void:
	_follow_camera()
	# The unseen flash lasts until the curtain opens, so that it is sure to be drawn.
	if _flash <= 0.0 or Curtain.is_shut():
		return
	_flash = maxf(_flash - delta * (0.6 + _flash * 5.0), 0.0)
	_show_flash()


## Picks one of the looks, from 0 to Dumps.THEMES - 1.
func show_theme(index: int) -> void:
	var place: Dictionary = _PLACES[posmod(index, _PLACES.size())]
	for part: StringName in [&"deep", &"middle", &"high", &"accent", &"shift", &"storm"]:
		_sky.set_shader_parameter(part, place[part])
	_sky.set_shader_parameter(&"lamp_colour", place.key)
	_sky.set_shader_parameter(&"back_colour", place.back)
	_key.light_color = place.key
	_back.light_color = place.back
	_fill_colour = place.fill
	_scenery.show_place(place)
	_show_flash()


## Lights up the surroundings for a moment. Strength is about 0.3 for a small group and 1 for the finale.
func flash(colour: Color, strength: float) -> void:
	_flash_colour = colour
	_flash = clampf(maxf(_flash, strength), 0.0, 1.0)
	_show_flash()


## Starts or stops the snow, to match the setting.
func apply_festive() -> void:
	_scenery.show_snow(Settings.festive_on)


## The number of lamps never changes, because a change makes the phone rebuild its shaders.
func _show_flash() -> void:
	_dome.visible = _flash > 0.0
	_dome_paint.set_shader_parameter(&"colour", _flash_colour)
	_dome_paint.set_shader_parameter(&"strength", _flash)
	_fill.light_color = _fill_colour.lerp(_flash_colour, minf(_flash * 1.5, 1.0))
	_fill.light_energy = _FILL_ENERGY + 0.9 * _flash
	_env.ambient_light_energy = _AMBIENT_ENERGY * (1.0 + 0.35 * _flash)


## The two soft lamps turn with the player, so the pile looks good from every side.
func _follow_camera() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var yaw: float = camera.global_rotation.y
	_fill.rotation = Vector3(-0.25, yaw + 0.9, 0)
	_back.rotation = Vector3(-0.55, yaw + PI - 0.7, 0)


func _make_clouds() -> void:
	if _clouds != null:
		return
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	_clouds = NoiseTexture3D.new()
	_clouds.width = 64
	_clouds.height = 64
	_clouds.depth = 64
	_clouds.seamless = true
	_clouds.noise = noise


func _make_world() -> void:
	_sky.set_shader_parameter(&"clouds", _clouds)
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 1.6
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.05
	_env.glow_hdr_scale = 2.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)


func _make_lights() -> void:
	_key.rotation_degrees = Vector3(-50, -6, 0)
	_key.light_energy = _KEY_ENERGY
	_key.light_angular_distance = 1.0
	_key.shadow_enabled = true
	_key.shadow_bias = 0.04
	_key.shadow_normal_bias = 1.2
	_key.shadow_blur = 1.6
	_key.shadow_opacity = 0.92
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.directional_shadow_max_distance = 32.0
	_key.directional_shadow_fade_start = 1.0
	_back.light_energy = 1.4
	for lamp: DirectionalLight3D in [_key, _fill, _back]:
		add_child(lamp)


func _make_dome() -> void:
	var ball := SphereMesh.new()
	ball.radius = 800.0
	ball.height = 1600.0
	ball.radial_segments = 16
	ball.rings = 8
	_dome.mesh = ball
	_dome.material_override = _dome_paint
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dome)
