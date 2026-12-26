class_name PanelDumpTile
extends ToyButton
## One dump to choose: its number, name, stars and a toy on a coloured tile.
## A locked one is grey, with a padlock in place of the toy and the stars. It cannot be pressed.

## The face of a tile for each theme, close to the colour of its sky.
const _FACES: Array[Color] = [Color("5a55dc"), Color("1a7fa6"), Color("de5a44"), Color("b23a9c")]
const _SURPRISE := Color("2a9d6a")
## The same orange as the Play button, which starts this dump.
const _NEXT_EDGE := Color("ff9d0a")
const _LOCKED := Color("8d8ba6")
const _LOCK: Texture2D = preload("res://game/ui/icons/panel_icon_lock.svg")
const _STAR: Texture2D = preload("res://game/ui/icons/panel_icon_star.svg")
const _STAR_ON := Color("ffd23f")
const _NARROWEST: float = 200.0
const _GLOW: Texture2D = preload("res://game/ui/menus/panel_glow.tres")
## The toy on each dump's tile, to go with its name.
const _TOYS: Array[String] = [
	"Helmet", "Sofa", "Toilet", "Crate", "Helmet", "Rocket",
	"Toilet", "Sofa", "Toilet", "Helmet", "Crate", "Rocket",
]

## The toys on the surprise tile, and how far down each one is.
const _HEAP: Array[Array] = [
	["Sofa", 132.0], ["Crate", 78.0], ["Rocket", 132.0], ["Toilet", 80.0], ["Helmet", 122.0],
]

var _dump: int
var _toys: Texture2D
var _is_current: bool = false
var _pulse: Tween
var _shine_amount: float = 0.0:
	set(value):
		_shine_amount = value
		queue_redraw()


## Toys is the picture made by PanelToys.
static func create(dump: int, toys: Texture2D) -> PanelDumpTile:
	var tile := PanelDumpTile.new()
	tile._dump = dump
	tile._toys = toys
	tile.accessibility_name = Dumps.named(dump)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size.y = 230 if dump == Dumps.SURPRISE else 300
	# Lets a drag that starts on a tile scroll the list.
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		tile.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return tile


## The tile that Play would start gets a bright edge that breathes.
func set_current(is_current: bool) -> void:
	_is_current = is_current
	if _pulse != null:
		_pulse.kill()
	queue_redraw()
	if is_current:
		_pulse = create_tween().set_ignore_time_scale().set_loops()
		_pulse.tween_property(self, "_shine_amount", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(self, "_shine_amount", 0.0, 0.7).set_trans(Tween.TRANS_SINE)


## Jumps up when it is chosen.
func hop() -> void:
	var jump: Tween = create_tween().set_ignore_time_scale()
	jump.tween_property(self, "offset_transform_position", Vector2(0, -26), 0.12).set_ease(Tween.EASE_OUT)
	jump.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.25) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)


func _draw() -> void:
	# Nothing to draw on until the list has been laid out.
	if size.x < _NARROWEST:
		return
	var is_surprise: bool = _dump == Dumps.SURPRISE
	var face: Color = _SURPRISE if is_surprise else _FACES[Dumps.ALL[_dump].theme]
	if disabled:
		face = _LOCKED
	if _is_current:
		var edge := Rect2(Vector2.ZERO, size).grow(9.0 + 5.0 * _shine_amount)
		draw_style_box(PanelPaint.box(_NEXT_EDGE, 62), edge)
	draw_style_box(PanelPaint.box(face, 52, 16, face.darkened(0.32)), Rect2(Vector2.ZERO, size))
	draw_style_box(PanelPaint.box(Color(1, 1, 1, 0.3), 4), Rect2(40, 10, size.x - 80, 8))
	if is_surprise:
		_draw_surprise()
	else:
		_draw_dump(face)


func _draw_dump(face: Color) -> void:
	draw_style_box(PanelPaint.box(face.darkened(0.2), 36), Rect2(16, size.y - 100, size.x - 32, 70))
	if disabled:
		draw_texture_rect(_LOCK, Rect2(size.x - 172, 42, 120, 120), false, Color(PanelSheet.PAPER, 0.85))
	else:
		_draw_toy(_TOYS[_dump % _TOYS.size()], Vector2(size.x - 112, 98), 230)
		_draw_stars(Vector2(26, 130), 57, face)
	var loud: Font = get_theme_font("font", "PlayButton")
	var number: String = str(_dump + 1)
	draw_string_outline(loud, Vector2(32, 116), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 108, 22, face.darkened(0.5))
	draw_string(loud, Vector2(32, 116), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 108, PanelSheet.PAPER)
	_draw_name()


## Long names are written smaller, so that they always fit.
func _draw_name() -> void:
	var body: Font = get_theme_font("font", "Label")
	var words: String = Dumps.named(_dump)
	var room: float = size.x - 72.0
	var width: float = body.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
	var letters: int = int(42.0 * minf(1.0, room * 0.97 / width))
	var at := Vector2(36, size.y - 51)
	draw_string(body, at, words, HORIZONTAL_ALIGNMENT_CENTER, room, letters, Color.WHITE)


func _draw_surprise() -> void:
	var loud: Font = get_theme_font("font", "PlayButton")
	for place: int in _HEAP.size():
		_draw_toy(_HEAP[place][0], Vector2(size.x - 336 + place * 68, _HEAP[place][1]), 158)
	draw_string_outline(loud, Vector2(36, 104), "Surprise!", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, 20, _SURPRISE.darkened(0.55))
	draw_string(loud, Vector2(36, 104), "Surprise!", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, PanelSheet.PAPER)
	var body: Font = get_theme_font("font", "Label")
	var words: String = "A new pile every time"
	draw_string(body, Vector2(38, 164), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE)


func _draw_toy(kind: String, middle: Vector2, width: float) -> void:
	var place := Rect2(middle - Vector2.ONE * width / 2.0, Vector2.ONE * width)
	draw_texture_rect(_GLOW, place.grow(4.0), false, Color(1, 1, 1, 0.35))
	draw_texture_rect_region(_toys, place, PanelToys.area_of(kind))


func _draw_stars(at: Vector2, width: float, face: Color) -> void:
	var earned: Array[bool] = Settings.stars_for(_dump)
	for star: int in 3:
		var slot := Rect2(at + Vector2(star * (width + 2.0), 0), Vector2.ONE * width)
		draw_texture_rect(_STAR, slot, false, face.darkened(0.5))
		if earned[star]:
			draw_texture_rect(_STAR, slot.grow(-5.0), false, _STAR_ON)
