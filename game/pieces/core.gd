class_name Core
extends RigidBody3D
## The glowing ball to drop out of the hold. It passes through the grate over the hatch.

## It has fallen all the way down to the pad under the hold.
signal reached_pad

const RADIUS: float = 0.55
const _STILL_SPEED: float = 0.2
## Low enough to be clear of the floor, so hiding it cannot block the hatch.
const _CLEAR: float = -1.1
## The size of the glowing ball inside the cage.
const _HEART: float = 0.43
## A ball that just fits around the cage.
const _FIT: float = 0.56
## Where it lands, on the pad under the hold.
const _PAD: float = -5.6
const _FALL_TIME: float = 0.46

## Set by the game once it has been counted. It is ignored from then on.
var has_left: bool = false

## Everything you can see. The body stops just under the floor, but this carries on down.
var _looks := Node3D.new()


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
	add_child(_looks)
	_build()


func _physics_process(_delta: float) -> void:
	if has_left and not freeze and position.y < _CLEAR:
		freeze = true
		collision_layer = 0
		collision_mask = 0
		hide()
		_fall_on()


## Drops the picture of it down to the pad, now that the body is parked.
func _fall_on() -> void:
	_looks.reparent(get_parent())
	_looks.reset_physics_interpolation()
	var top: float = _looks.position.y
	var fall: Tween = _looks.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# It is already moving, so it starts at that speed and gets faster.
	fall.tween_method(func(done: float) -> void:
		_looks.position.y = lerpf(top, _PAD, done * (0.45 + 0.55 * done)), 0.0, 1.0, _FALL_TIME)
	fall.tween_callback(reached_pad.emit)
	fall.tween_property(_looks, "scale", Vector3.ONE * 1.5, 0.07).set_ease(Tween.EASE_OUT)
	fall.tween_property(_looks, "scale", Vector3.ONE * 0.05, 0.15).set_ease(Tween.EASE_IN)
	fall.tween_callback(_looks.queue_free)
	StarTrail.behind(_looks, _trail_colour())


func _trail_colour() -> Color:
	return StarTrail.CYAN


func _build() -> void:
	HeroLooks.show_solid(_looks, HeroLooks.ball(_HEART), HeroLooks.paint("plasma"))
	HeroLooks.show_solid(_looks, HeroLooks.cage(), HeroLooks.paint("cage"), true)
	# A copy shows through the junk, so you always know where the core is.
	HeroLooks.show(_looks, HeroLooks.ball(_FIT), HeroLooks.paint("core_ghost", {}, 2))
	HeroLooks.show(_looks, HeroLooks.square(2.3), HeroLooks.paint("halo", {&"strength": 0.32}))
	HeroLooks.show(_looks, ToyMesh.confetti(7, 14), HeroLooks.paint("comets", {}, 3))
	_add_light(Color("5fe9ff"))


func _add_light(colour: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = 2.6
	light.omni_attenuation = 1.3
	light.light_energy = 2.6
	light.light_specular = 0.3
	# It lights the junk, not the thing it sits in.
	light.light_cull_mask = ~HeroLooks.LAYER
	_looks.add_child(light)


## The speed it gains when a group at these places goes off.
func pull_from(places: Array[Vector3]) -> Vector3:
	return Pull.on_core(position, places)


func is_still() -> bool:
	return has_left or linear_velocity.length() < _STILL_SPEED


func is_out() -> bool:
	return position.y < -0.05
