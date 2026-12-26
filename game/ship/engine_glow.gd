class_name EngineGlow
extends Node3D
## The glow of the ship's engine, once every core is home.

const _PLACE := Vector3(-2.95, 1.1, 0.02)
const _SIZE: float = 0.5
## Over the picture of the hull.
const _ORDER: int = 3

var _age: float = 0.0
var _parts: Array[MeshInstance3D] = []


func _ready() -> void:
	position = _PLACE
	_add(_SIZE * 5.0, Color(0.95, 0.32, 0.08))
	_add(_SIZE * 2.4, Color(1.0, 0.6, 0.18))
	_add(_SIZE, Color(1.0, 0.95, 0.8))


func show_count(count: int) -> void:
	visible = count >= Dumps.ALL.size()


func _process(delta: float) -> void:
	_age += delta
	for i: int in _parts.size():
		_parts[i].scale = Vector3.ONE * (1.0 + 0.07 * sin(_age * (9.0 + i * 5.0)) + 0.05 * sin(_age * 2.3))


func _add(size: float, colour: Color) -> void:
	_parts.append(Looks.show(self, HeroLooks.square(size), Looks.soft_glow(colour, _ORDER)))
