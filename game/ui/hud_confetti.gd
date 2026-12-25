class_name UiConfetti
extends Control
## Paper scraps and sparks that fly over the screen and fall. Drawn by one node.

const _COLOURS: Array[Color] = [
	Color("ff9f43"), Color("ff6f8a"), Color("4f7dff"), Color("37c978"), Color("ffffff"), Color("ffd23c"), Color("b07bff")
]
const _GRAVITY: float = 1500.0
const _DRAG: float = 1.5
const _LIMIT: int = 320

var _scraps: Array[Scrap] = []


class Scrap:
	var at: Vector2
	var speed: Vector2
	var turn: float
	var spin: float
	var flip: float
	var flip_speed: float
	var size: Vector2
	var colour: Color
	var age: float = 0.0
	var life: float


func _ready() -> void:
	set_process(false)


## Throws scraps outward from a point, in this control's own coordinates.
func burst(from: Vector2, count: int, power: float, colours: Array[Color] = _COLOURS) -> void:
	for i: int in count:
		var way := Vector2.from_angle(randf() * TAU)
		_add(from, way * power * randf_range(0.25, 1.0) + Vector2.UP * power * 0.35, colours, randf_range(0.7, 1.3))


## Two party poppers firing up from the bottom corners.
func cannons(count: int) -> void:
	for i: int in count:
		var is_left: bool = i % 2 == 0
		var from := Vector2(-20.0 if is_left else size.x + 20.0, size.y * 0.8)
		var way := Vector2.from_angle(-PI / 2.0 + randf_range(0.1, 0.65) * (1.0 if is_left else -1.0))
		_add(from, way * randf_range(1700.0, 3900.0), _COLOURS, randf_range(2.4, 4.2))


## Scraps drifting down from above the screen.
func rain(count: int) -> void:
	for i: int in count:
		_add(Vector2(randf() * size.x, randf_range(-900.0, -30.0)), Vector2(0, 300), _COLOURS, randf_range(4.0, 6.0))


func _add(at: Vector2, speed: Vector2, colours: Array[Color], life: float) -> void:
	if _scraps.size() >= _LIMIT:
		return
	var scrap := Scrap.new()
	scrap.at = at
	scrap.speed = speed
	scrap.turn = randf() * TAU
	scrap.spin = randf_range(-6.0, 6.0)
	scrap.flip = randf() * TAU
	scrap.flip_speed = randf_range(5.0, 13.0)
	scrap.size = Vector2(randf_range(16.0, 30.0), randf_range(24.0, 42.0))
	scrap.colour = colours.pick_random()
	scrap.life = life
	_scraps.append(scrap)
	set_process(true)


func _process(delta: float) -> void:
	for i: int in range(_scraps.size() - 1, -1, -1):
		var scrap: Scrap = _scraps[i]
		scrap.age += delta
		if scrap.age > scrap.life or scrap.at.y > size.y + 60.0:
			_scraps[i] = _scraps[-1]
			_scraps.pop_back()
			continue
		scrap.speed = scrap.speed * exp(-_DRAG * delta) + Vector2(0, _GRAVITY * 0.6 * delta)
		scrap.at += (scrap.speed + Vector2(sin(scrap.flip) * 60.0, 0)) * delta
		scrap.turn += scrap.spin * delta
		scrap.flip += scrap.flip_speed * delta
	set_process(not _scraps.is_empty())
	queue_redraw()


func _draw() -> void:
	for scrap: Scrap in _scraps:
		var tilt: float = cos(scrap.flip)
		draw_set_transform(scrap.at, scrap.turn, Vector2(1.0, tilt))
		var colour: Color = scrap.colour.darkened(0.14) if tilt < 0.0 else scrap.colour
		colour.a = clampf((scrap.life - scrap.age) * 3.0, 0.0, 1.0)
		draw_rect(Rect2(-scrap.size / 2.0, scrap.size), colour)
