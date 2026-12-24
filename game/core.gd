class_name Core
extends RigidBody3D
## The glowing ball to drop out of the hold. It passes through the grate over the hatch.

const RADIUS: float = 0.55
const _STILL_SPEED: float = 0.2


func _init() -> void:
	mass = 12.0
	collision_layer = Layers.CORE
	collision_mask = Layers.HOLD | Layers.JUNK | Layers.CORE
	var slick := PhysicsMaterial.new()
	slick.friction = 0.1
	physics_material_override = slick
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = ball
	add_child(collider)
	_add_model(Color("fff3c4"), false)
	# A faint copy shows through the junk, so you always know where the core is.
	_add_model(Color(1.0, 0.95, 0.7, 0.4), true)
	var light := OmniLight3D.new()
	light.light_color = Color("ffe08a")
	light.omni_range = 3.0
	light.light_energy = 2.0
	add_child(light)


func is_still() -> bool:
	return linear_velocity.length() < _STILL_SPEED


func is_out() -> bool:
	return position.y < -0.05


func _add_model(colour: Color, through: bool) -> void:
	var ball := SphereMesh.new()
	ball.radius = RADIUS
	ball.height = RADIUS * 2.0
	ball.material = Effects.glow(colour, through)
	var model := MeshInstance3D.new()
	model.mesh = ball
	add_child(model)
