class_name PanelLights
extends RefCounted
## The lighting for the small 3D pictures in the menus: a warm key, a cool rim and a soft sky.


static func add_to(view: SubViewport, above: Color, below: Color) -> void:
	var sky_paint := ProceduralSkyMaterial.new()
	sky_paint.sky_top_color = Color("aab8ff")
	sky_paint.sky_horizon_color = above
	sky_paint.ground_horizon_color = above
	sky_paint.ground_bottom_color = below
	sky_paint.ground_curve = 0.18
	sky_paint.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_paint
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var look := Environment.new()
	look.background_mode = Environment.BG_SKY
	look.sky = sky
	look.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	look.ambient_light_energy = 0.75
	look.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	look.glow_enabled = true
	look.glow_intensity = 0.5
	look.glow_bloom = 0.05
	look.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = look
	view.add_child(world)
	_add_sun(view, Vector3(-52, 25, 0), Color("fff0dc"), 1.35, true)
	_add_sun(view, Vector3(-20, -150, 0), Color("8fa4ff"), 0.7, false)


static func _add_sun(view: SubViewport, turn: Vector3, colour: Color, power: float, has_shadow: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = turn
	sun.light_color = colour
	sun.light_energy = power
	sun.light_specular = 0.6
	sun.shadow_enabled = has_shadow
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 20.0
	sun.shadow_blur = 1.5
	view.add_child(sun)
