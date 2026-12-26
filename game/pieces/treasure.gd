class_name Treasure
extends Core
## A golden toilet to rescue. It moves exactly like the core and never matches.

## How much harder it is pulled sideways than the core.
static var tug: float = 2.0

const GOLD := Color("ffc21a")
const BEAM_TIME: float = 1.1
## How far it swings around the beam on its way up, and how many times.
const _SWING: float = 0.32
const _TURNS: float = 1.5
## The top of the tank, where the Santa hat sits.
const _HAT_AT := Vector3(-0.17, 0.575, -0.36)
## How much closer it is shown during the ride, so that junk cannot hide it.
const _IN_FRONT: float = 3.0

var _solid: Array[MeshInstance3D] = []
var _ghosts: Array[MeshInstance3D] = []
var _hat: Array[MeshInstance3D] = []


func pull_from(places: Array[Vector3]) -> Vector3:
	return super(places) * Vector3(tug, 1.0, tug)


## Rises along the beam into the pod in a happy spiral, shrinking as it goes.
func leave_by(beam: RescueBeam) -> void:
	freeze = true
	collision_layer = 0
	collision_mask = 0
	for ghost: MeshInstance3D in _ghosts:
		ghost.hide()
	for model: MeshInstance3D in _solid:
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	StarTrail.behind(self, StarTrail.GOLD)
	var ride: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	ride.tween_method(_ride.bind(transform, beam.pod_place()), 0.0, 1.0, BEAM_TIME)
	ride.tween_callback(hide)
	beam.leave(BEAM_TIME)


func _ride(done: float, start: Transform3D, pod: Vector3) -> void:
	var along: float = ease(done, 2.2)
	var turn: float = done * TAU * _TURNS
	var out: float = _SWING * sin(done * PI)
	var size: float = lerpf(1.0, 0.1, ease(done, 3.0)) * (1.0 + 0.18 * sin(minf(done * 4.0, 1.0) * PI))
	var spin := Basis(Vector3.UP, done * TAU * _TURNS) * start.basis.orthonormalized()
	var place: Vector3 = start.origin.lerp(pod, along) + Vector3(0, sin(turn), 1.0 - cos(turn)) * out
	transform = Transform3D(spin.scaled(Vector3.ONE * size), place)
	for model: MeshInstance3D in _solid:
		(model.material_override as ShaderMaterial).set_shader_parameter(&"nearer", _IN_FRONT * minf(done * 6.0, 1.0))


func _trail_colour() -> Color:
	return StarTrail.GOLD


func _build() -> void:
	var model: Mesh = HeroLooks.toilet()
	_solid.append(HeroLooks.show_solid(_looks, model, HeroLooks.paint("gold")))
	_ghosts.append(HeroLooks.show(_looks, model, HeroLooks.paint("gold_ghost", {}, 2)))
	_ghosts.append(HeroLooks.show(_looks, model, HeroLooks.paint("ink", {}, 1)))
	if Settings.festive_on:
		_wear_hat()
	HeroLooks.show(_looks, HeroLooks.square(3.0), HeroLooks.paint("halo", {
		&"colour": Color("ffb52e"), &"strength": 0.2, &"rays": 0.85, &"hole": 0.45, &"clear": 0.08}))
	HeroLooks.show(_looks, ToyMesh.confetti(16, 1, Vector2(0.0, 1.0)), HeroLooks.paint("stars", {}, 3))
	_add_light(GOLD)


func _wear_hat() -> void:
	var lean := Transform3D(Basis.from_euler(Vector3(0.05, 0.4, 0.2)), _HAT_AT)
	_solid.append(HeroLooks.show_solid(_looks, HeroLooks.santa_hat(), HeroLooks.paint("toy", {&"roughness": 0.6})))
	_ghosts.append(HeroLooks.show(_looks, HeroLooks.santa_hat(), HeroLooks.paint("gold_ghost", {
		&"keep_paint": 1.0, &"line": Color("fff3ea")}, 2)))
	_solid[-1].transform = lean
	_ghosts[-1].transform = lean
	_hat = [_solid[-1], _ghosts[-1]]


## Puts the hat on or takes it off, to match the setting.
func apply_festive() -> void:
	if has_left:
		return
	if Settings.festive_on and _hat.is_empty():
		_wear_hat()
	for part: MeshInstance3D in _hat:
		part.visible = Settings.festive_on
