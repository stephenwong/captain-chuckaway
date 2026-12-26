class_name ResultPicture
extends Control
## The little picture over the results: the core flying free, or still squashed among the junk.

const _CORE: Texture2D = preload("res://game/ui/icons/hud_icon_core.svg")
const _TOILET: Texture2D = preload("res://game/ui/icons/hud_icon_golden_toilet.svg")
## Each piece of junk: its picture, middle, size and lean. The core is drawn before the last two.
const _JUNK: Array[Dictionary] = [
	{"icon": preload("res://game/ui/icons/hud_icon_helmet.svg"), "at": Vector2(-150, 34), "size": 190.0, "lean": -0.3},
	{"icon": preload("res://game/ui/icons/hud_icon_rocket.svg"), "at": Vector2(148, 10), "size": 210.0, "lean": 0.35},
	{"icon": preload("res://game/ui/icons/hud_icon_crate.svg"), "at": Vector2(-78, 84), "size": 150.0, "lean": 0.2},
	{"icon": preload("res://game/ui/icons/hud_icon_sofa.svg"), "at": Vector2(84, 84), "size": 180.0, "lean": -0.12},
]
const _HAT: Texture2D = preload("res://game/ui/icons/hud_icon_hat.svg")
const _GLOW: Texture2D = preload("res://game/ui/results/hud_glow.tres")
const _CYAN := Color("4ff5e6")
const _GOLD := Color("ffd23c")

var _is_won: bool = false
var _has_toilet: bool = false
var _time: float = 0.0


func _ready() -> void:
	set_process(false)


func start(is_won: bool, has_toilet: bool) -> void:
	_is_won = is_won
	_has_toilet = has_toilet
	_time = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _is_won:
		_draw_free()
	else:
		_draw_stuck()


func _draw_free() -> void:
	var middle := Vector2(size.x / 2.0, size.y / 2.0)
	var apart: float = 140.0 if _has_toilet else 0.0
	var core := middle + Vector2(-apart, sin(_time * 2.2) * 12.0)
	var pulse: float = 1.0 + sin(_time * 3.0) * 0.06
	_draw_icon(_GLOW, core, 520.0 * pulse, 0.0, _CYAN)
	if _has_toilet:
		var toilet := middle + Vector2(apart, sin(_time * 2.2 + 1.6) * 12.0)
		_draw_icon(_GLOW, toilet, 520.0 * pulse, 0.0, _GOLD)
		_draw_icon(_TOILET, toilet, 236.0, sin(_time * 1.7) * 0.1)
	_draw_core(core, 236.0, sin(_time * 1.3) * 0.12)


## The core tries to wriggle free and the junk jiggles with it.
func _draw_stuck() -> void:
	var middle := Vector2(size.x / 2.0, size.y / 2.0)
	var effort: float = pow(maxf(sin(_time * 1.6), 0.0), 6.0)
	var wriggle: float = sin(_time * 34.0) * effort
	for i: int in _JUNK.size():
		if i == _JUNK.size() - 2:
			_draw_core(middle + Vector2(wriggle * 5.0, -14.0 * effort), 190.0, wriggle * 0.07)
		var junk: Dictionary = _JUNK[i]
		var push: float = wriggle * (3.0 if i % 2 == 0 else -3.0)
		_draw_icon(junk.icon, middle + junk.at + Vector2(push, 0.0), junk.size, junk.lean + wriggle * 0.02)


## At Christmas the core wears a hat.
func _draw_core(at: Vector2, width: float, turn: float) -> void:
	_draw_icon(_CORE, at, width, turn)
	if Settings.festive_on:
		_draw_icon(_HAT, at + Vector2(0.1, -0.48).rotated(turn) * width, width * 0.62, turn + 0.15)


func _draw_icon(icon: Texture2D, at: Vector2, width: float, turn: float, tint := Color.WHITE) -> void:
	draw_set_transform(at, turn)
	draw_texture_rect(icon, Rect2(-Vector2.ONE * width / 2.0, Vector2.ONE * width), false, tint)
	draw_set_transform(Vector2.ZERO)
