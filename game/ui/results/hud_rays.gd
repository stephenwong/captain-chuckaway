class_name UiRays
extends Control
## Slowly turning beams of light behind something worth looking at.

@export var colour := Color("ffd23c")
@export var beams: int = 12
@export var turn_speed: float = 0.25

var _turn: float = 0.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_turn += delta * turn_speed
		queue_redraw()


func _draw() -> void:
	var reach: float = size.x / 2.0
	var clear := Color(colour, 0.0)
	draw_set_transform(size / 2.0, _turn)
	for i: int in beams:
		var angle: float = TAU * i / beams
		var half: float = TAU / beams * 0.25
		draw_polygon(
			[Vector2.ZERO, Vector2.from_angle(angle - half) * reach, Vector2.from_angle(angle + half) * reach],
			[colour, clear, clear]
		)
