class_name StarTrail
extends CPUParticles3D
## Stars left behind by something on the move. They stop when it hides or is gone.

const GOLD := Color("ffbd38")
const CYAN := Color("38dcff")
const _SIZE: float = 0.2

var _leader: Node3D


static func behind(leader: Node3D, colour: Color) -> StarTrail:
	var trail := StarTrail.new()
	trail._leader = leader
	trail._build(colour)
	trail.position = leader.position
	leader.get_parent().add_child(trail)
	return trail


func _process(_delta: float) -> void:
	if not emitting:
		return
	if is_instance_valid(_leader) and _leader.visible:
		position = _leader.get_global_transform_interpolated().origin - (get_parent() as Node3D).global_position
	else:
		stop()


## Lets the last stars fade, then goes.
func stop() -> void:
	if emitting:
		emitting = false
		get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _build(colour: Color) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var star := QuadMesh.new()
	star.size = Vector2.ONE * _SIZE
	star.material = HeroLooks.paint("trail", {&"colour": colour}, 3)
	mesh = star
	amount = 32
	lifetime = 0.75
	local_coords = false
	emission_shape = EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.22
	spread = 180.0
	gravity = Vector3(0, -1.2, 0)
	initial_velocity_min = 0.2
	initial_velocity_max = 0.9
	scale_amount_min = 0.4
	scale_amount_max = 1.2
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	scale_amount_curve = fade
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
