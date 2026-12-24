class_name Finale
extends Node
## The win: slow motion as the core drops out, then the whole pile collapses after it.

signal finished

const _SLOW_MOTION: float = 0.18

@onready var _pile: Pile = %Pile
@onready var _camera: ViewCamera = %Camera
@onready var _effects: Effects = %Effects


func play() -> void:
	Engine.time_scale = _SLOW_MOTION
	_effects.core_dropped()
	var show: Tween = create_tween().set_ignore_time_scale()
	show.tween_method(_camera.move_to_hatch, 0.0, 1.0, 0.9) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	show.tween_callback(_collapse_everything)
	show.tween_interval(1.1)
	show.tween_callback(finished.emit)


func _collapse_everything() -> void:
	Engine.time_scale = 1.0
	_pile.core.freeze = true
	var point: Vector3 = _pile.core.global_position
	for body: JunkBody in _pile.pieces():
		body.show_look(JunkBody.Look.READY)
		# The nearest go first, so the pile seems to drain through the hatch.
		body.suck_into(point, 0.2 + 0.09 * body.global_position.distance_to(point))
	_effects.core_exploded(point)
	var back: Tween = create_tween()
	back.tween_method(_camera.move_to_hatch, 1.0, 0.0, 0.7) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)


## Slow motion belongs to the whole engine, so never leave it on.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
