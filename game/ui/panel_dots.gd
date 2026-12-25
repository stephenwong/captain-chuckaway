class_name PanelDots
extends Control
## A row of dots showing which page is open. The open one is a longer pill.

const _GAP: float = 46.0
const _SIZE: float = 24.0
const _STRETCH: float = 40.0

var _count: int = 0
## Slides between page numbers.
var _at: float = 0.0:
	set(value):
		_at = value
		queue_redraw()
var _slide: Tween


func setup(count: int) -> void:
	_count = count
	custom_minimum_size.y = _SIZE + 8.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_page(page: int) -> void:
	if _slide != null:
		_slide.kill()
	_slide = create_tween().set_ignore_time_scale()
	_slide.tween_property(self, "_at", float(page), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _draw() -> void:
	var x: float = (size.x - _GAP * (_count - 1) - _STRETCH - _SIZE) / 2.0
	for dot: int in _count:
		var open: float = clampf(1.0 - absf(_at - dot), 0.0, 1.0)
		var paint := Color("d3bd92").lerp(Color("ff6b81"), open)
		var left := Vector2(x + _SIZE / 2.0, size.y / 2.0)
		var right: Vector2 = left + Vector2(_STRETCH * open, 0)
		if open > 0.0:
			draw_line(left, right, paint, _SIZE)
			draw_circle(right, _SIZE / 2.0, paint, true, -1.0, true)
		draw_circle(left, _SIZE / 2.0, paint, true, -1.0, true)
		x += _GAP + _STRETCH * open
