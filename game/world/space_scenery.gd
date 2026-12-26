class_name SpaceScenery
extends Node3D
## The far-off things around the pile: stars, planets, drifting rocks, dust and snow. Backdrop makes one.

const _STARS: int = 4200
const _STAR_FAR: float = 900.0

## Slow to make, so they are kept for the next scene.
static var _stars: MultiMesh

var _clouds: NoiseTexture3D
var _planets: Array[Planet] = []
var _rocks: ShaderMaterial = WorldParts.paint("rocks")
var _dust: ShaderMaterial = WorldParts.paint("motes", -10)
var _snow: MultiMeshInstance3D
## Everything is scattered with the same dice, so a change of order moves all that comes after it.
var _dice := RandomNumberGenerator.new()


static func create(clouds: NoiseTexture3D) -> SpaceScenery:
	var scenery := SpaceScenery.new()
	scenery._clouds = clouds
	return scenery


func _ready() -> void:
	_dice.seed = 77
	_make_stars()
	_make_planets()
	_make_rocks()
	_make_dust()


## Takes one of the places in Backdrop.
func show_place(place: Dictionary) -> void:
	_planets[0].paint(place.planet, place.planet_light, place.air, place.deep)
	_planets[1].paint(place.moon, place.moon_light, place.air, place.deep)
	_planets[2].paint(place.moon, place.planet_light, place.air, place.deep)
	_rocks.set_shader_parameter(&"dark", (place.deep as Color).lerp(place.middle as Color, 0.45))
	_rocks.set_shader_parameter(&"light", (place.high as Color).lerp(place.key as Color, 0.3))
	_rocks.set_shader_parameter(&"air", place.back)
	_dust.set_shader_parameter(&"tint", (place.accent as Color).lerp(Color.WHITE, 0.35))


## Starts or stops the snow.
func show_snow(is_on: bool) -> void:
	if is_on and _snow == null:
		var paint: ShaderMaterial = WorldParts.paint("motes", -10)
		_snow = _make_motes(paint, 420, 0.10, 0.24)
		paint.set_shader_parameter(&"tint", Color("e6ecff"))
		paint.set_shader_parameter(&"strength", 0.5)
		paint.set_shader_parameter(&"drift", Vector3(0, -0.8, 0))
		paint.set_shader_parameter(&"sway", 0.9)
	if _snow != null:
		_snow.visible = is_on


func _make_stars() -> void:
	if _stars == null:
		_stars = _scatter_stars()
	var paint: ShaderMaterial = WorldParts.paint("stars", -20)
	_add_crowd(_stars, paint)
	_make_shooting_star()


func _make_shooting_star() -> void:
	var streak := QuadMesh.new()
	streak.size = Vector2(2, 2)
	var paint: ShaderMaterial = WorldParts.paint("shooting_star", -19)
	var model := MeshInstance3D.new()
	model.mesh = streak
	model.material_override = paint
	_add_scenery(model)


func _scatter_stars() -> MultiMesh:
	var crowd: MultiMesh = _crowd(_STARS, true)
	for i: int in _STARS:
		var way := Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()).normalized()
		if i % 3 == 0:
			# A third of them gather along the band of gas.
			way = (way - way.project(Vector3(0.45, 0.83, -0.32)) * _dice.randf_range(0.7, 1.0)).normalized()
		var is_sparkle: bool = i % 110 == 0
		var size: float = _STAR_FAR * (0.0030 + 0.0056 * pow(_dice.randf(), 7.0))
		if is_sparkle:
			size = _STAR_FAR * _dice.randf_range(0.014, 0.024)
		var colour: Color = Color("aebcff").lerp(Color("ffe2cc"), _dice.randf()) * _dice.randf_range(0.35, 1.0)
		var details := Color(size, _dice.randf(), _dice.randf_range(0.6, 2.4), 1.0 if is_sparkle else 0.0)
		crowd.set_instance_transform(i, Transform3D(Basis.IDENTITY, way * _STAR_FAR))
		crowd.set_instance_color(i, colour)
		crowd.set_instance_custom_data(i, details)
	return crowd


## The first two are in sight from the two views that a pile can start from. Each is lit from the
## side that shows, which looks better than one true sun.
func _make_planets() -> void:
	_add_planet(Vector3(-0.63, -0.21, -0.72), 27.0, 0.6, Vector3(0.35, 0.0, -0.42), Vector3(0.9, 0.5, -0.38), true)
	_add_planet(Vector3(0.62, -0.17, -0.74), 25.0, 0.0, Vector3(0.2, 0.0, 0.3), Vector3(-0.55, 0.62, 0.42), false)
	_add_planet(Vector3(0.25, -0.24, 0.9), 14.0, 1.0, Vector3(0.1, 0.0, 0.5), Vector3(0.5, 0.7, -0.3), false)


func _add_planet(
	way: Vector3, size: float, bands: float, tilt: Vector3, sun: Vector3, has_ring: bool
) -> void:
	var planet: Planet = Planet.create(size, _clouds, sun, bands, has_ring)
	planet.position = way.normalized() * 230.0
	planet.rotation = tilt
	add_child(planet)
	_planets.append(planet)


func _make_rocks() -> void:
	_scatter_rocks(WorldParts.mesh("rock", _build_rock), 34)
	_scatter_rocks(WorldParts.mesh("crate", _build_crate), 10)


func _build_crate() -> Mesh:
	var crate := HullMesh.new()
	crate.add_box(Vector3(1.5, 1.5, 1.5), Vector3.ZERO, 0.2, Color.WHITE)
	for side: float in [-1.0, 1.0]:
		crate.add_box(Vector3(1.75, 0.35, 0.35), Vector3(0, 0.7 * side, 0.7), 0.12, Color.WHITE)
		crate.add_box(Vector3(1.75, 0.35, 0.35), Vector3(0, 0.7 * side, -0.7), 0.12, Color.WHITE)
	return crate.commit()


## All of them are further out than the camera ever goes, so none can pass in front of the hold.
func _scatter_rocks(mesh: Mesh, amount: int) -> void:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_custom_data = true
	crowd.mesh = mesh
	crowd.instance_count = amount
	for i: int in amount:
		var around: float = TAU * (i + _dice.randf() * 0.8) / amount
		var away: float = _dice.randf_range(34.0, 85.0)
		var at := Vector3(sin(around) * away, _dice.randf_range(-0.62, 0.25) * away, cos(around) * away)
		var size: float = _dice.randf_range(0.25, 0.75) * away / 45.0
		crowd.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
		crowd.set_instance_custom_data(i, Color(_dice.randf(), _dice.randf(), _dice.randf(), _dice.randf()))
	_add_crowd(crowd, _rocks)


## A ball pushed in and out by noise, so it looks like a lump of rock.
func _build_rock() -> Mesh:
	var bumps := FastNoiseLite.new()
	bumps.seed = 5
	bumps.frequency = 0.55
	bumps.fractal_octaves = 2
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 12
	var tool := SurfaceTool.new()
	tool.create_from(ball, 0)
	var parts: Array = tool.commit_to_arrays()
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	for i: int in points.size():
		points[i] *= Vector3(1.0, 0.78, 0.86) * (1.0 + 0.55 * bumps.get_noise_3dv(points[i] * 1.6))
	tool.clear()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color.WHITE)
	tool.set_smooth_group(0)
	for index: int in parts[Mesh.ARRAY_INDEX]:
		tool.add_vertex(points[index])
	tool.index()
	tool.generate_normals()
	return tool.commit()


func _make_dust() -> void:
	_make_motes(_dust, 260, 0.05, 0.16)


## Specks in a wide ring outside the camera's reach, so they only ever drift behind the hold.
func _make_motes(paint: ShaderMaterial, amount: int, small: float, large: float) -> MultiMeshInstance3D:
	var crowd: MultiMesh = _crowd(amount, false)
	for i: int in amount:
		var around: float = _dice.randf() * TAU
		var away: float = _dice.randf_range(21.0, 48.0)
		var at := Vector3(sin(around) * away, _dice.randf_range(-25.0, 25.0), cos(around) * away)
		crowd.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		crowd.set_instance_custom_data(i, Color(_dice.randf_range(small, large), _dice.randf(), _dice.randf(), 0))
	return _add_crowd(crowd, paint)


## An empty crowd of flat squares that always face the camera.
func _crowd(amount: int, has_colours: bool) -> MultiMesh:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = has_colours
	crowd.use_custom_data = true
	var square := QuadMesh.new()
	square.size = Vector2(2, 2)
	crowd.mesh = square
	crowd.instance_count = amount
	return crowd


func _add_crowd(crowd: MultiMesh, paint: ShaderMaterial) -> MultiMeshInstance3D:
	var model := MultiMeshInstance3D.new()
	model.multimesh = crowd
	model.material_override = paint
	_add_scenery(model)
	return model


## For things that a shader moves, which the engine would otherwise think are out of sight.
func _add_scenery(model: GeometryInstance3D) -> void:
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	add_child(model)
