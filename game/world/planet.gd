class_name Planet
extends Node3D
## A far-off world with a glowing edge, and a ring if it is given one.

const _HALO_SIZE: float = 1.32
const _RING_SIZE: float = 2.15

var _ground: ShaderMaterial = WorldParts.paint("planet")
var _air: ShaderMaterial = WorldParts.paint("halo", -15)
var _ring: ShaderMaterial = WorldParts.paint("ring", -14)


## Sun points from the planet to its light. Bands is 0 for land and sea, and 1 for a striped gas giant.
static func create(size: float, clouds: Texture3D, sun: Vector3, bands: float, has_ring: bool) -> Planet:
	var planet := Planet.new()
	planet.scale = Vector3.ONE * size
	planet._build(clouds, sun, bands, has_ring)
	return planet


func paint(base: Color, light: Color, air: Color, dark: Color) -> void:
	_ground.set_shader_parameter(&"base", base)
	_ground.set_shader_parameter(&"light", light)
	_ground.set_shader_parameter(&"air", air)
	_ground.set_shader_parameter(&"dark", dark.lerp(base, 0.12))
	_air.set_shader_parameter(&"air", air)
	_ring.set_shader_parameter(&"colour", light.lerp(air, 0.35))


func _build(clouds: Texture3D, sun: Vector3, bands: float, has_ring: bool) -> void:
	_ground.set_shader_parameter(&"clouds", clouds)
	_ground.set_shader_parameter(&"bands", bands)
	_ground.set_shader_parameter(&"ring_shade", 1.0 if has_ring else 0.0)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	_add(ball, _ground, sun)
	_air.set_shader_parameter(&"inner", 1.0 / _HALO_SIZE)
	var square := QuadMesh.new()
	square.size = Vector2.ONE * 2.0 * _HALO_SIZE
	_add(square, _air, sun)
	if has_ring:
		var flat := PlaneMesh.new()
		flat.size = Vector2.ONE * 2.0 * _RING_SIZE
		_add(flat, _ring, sun)


func _add(mesh: Mesh, look: ShaderMaterial, sun: Vector3) -> void:
	look.set_shader_parameter(&"sun", sun)
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = look
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
