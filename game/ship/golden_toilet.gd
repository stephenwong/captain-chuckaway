class_name GoldenToilet
extends Node3D
## The rescued golden toilet, on show in the ship's bathroom. Its feet are at the origin.

## Its own model has its middle at the origin, and is about a metre tall.
const _LIFT: float = 0.5
const _TURN: float = -0.5
## The top of the tank, as in Treasure.
const _HAT_AT := Vector3(-0.17, 0.575, -0.36)
const _FLUSH_TIME: float = 0.9

var _body := Node3D.new()
var _hat: MeshInstance3D
var _shine: ShaderMaterial = HeroLooks.paint("halo", {
	&"colour": Color("ffb52e"), &"strength": 0.14, &"rays": 0.85, &"hole": 0.45, &"clear": 0.08,
})
var _flush: Tween


func _ready() -> void:
	add_child(_body)
	_body.position.y = _LIFT
	_body.rotation.y = _TURN
	HeroLooks.show(_body, HeroLooks.toilet(), HeroLooks.paint("gold"))
	_hat = HeroLooks.show(_body, HeroLooks.santa_hat(), HeroLooks.paint("toy", {&"roughness": 0.6}))
	_hat.transform = Transform3D(Basis.from_euler(Vector3(0.05, 0.4, 0.2)), _HAT_AT)
	HeroLooks.show(_body, HeroLooks.square(2.0), _shine)
	HeroLooks.show(_body, ToyMesh.confetti(10, 1, Vector2(0.0, 1.0)), HeroLooks.paint("stars", {}, 1))
	apply_festive()


## Puts the hat on or takes it off, to match the setting.
func apply_festive() -> void:
	_hat.visible = Settings.festive_on


## Wobbles, hops and shines, with the sound of a flush.
func flush() -> void:
	Sound.toilet_flushed()
	ToyButton.buzz(60)
	if _flush != null:
		_flush.kill()
	_flush = create_tween()
	_flush.tween_method(_wobble, 0.0, 1.0, _FLUSH_TIME)


func _wobble(part: float) -> void:
	var left: float = 1.0 - part
	var squash: float = sin(part * TAU * 3.0) * 0.14 * left
	_body.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
	_body.position.y = _LIFT + absf(sin(part * PI * 3.0)) * 0.16 * left
	_body.rotation = Vector3(0, _TURN + sin(part * TAU * 2.0) * 0.3 * left, sin(part * TAU * 4.0) * 0.1 * left)
	_shine.set_shader_parameter(&"strength", 0.14 + 0.4 * sin(part * PI))
