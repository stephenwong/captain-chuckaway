class_name DumpPicker
extends PanelSheet
## Every dump as a coloured tile with the stars earned there. Those still to come are locked.

## The player chose a dump, or Dumps.SURPRISE.
signal picked(index: int)

const _COLUMNS: int = 2
const _GAP: int = 28
const _FADE: int = 30

var _toys := PanelToys.new()
var _scroll := ScrollContainer.new()
var _count := Label.new()
var _tiles: Dictionary[int, PanelDumpTile] = {}
## True once a tile has been pressed, so that two quick taps cannot pick two dumps.
var _has_picked: bool = false


func _title() -> String:
	return "Pick a dump"


func _is_tall() -> bool:
	return true


func _build() -> void:
	add_child(_toys)
	_rows.add_child(_make_count())
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 24
	var frame := MarginContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_scroll)
	frame.add_child(_make_fade(true))
	frame.add_child(_make_fade(false))
	_rows.add_child(frame)
	# The margin leaves room for the bright edge of the current tile.
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_right"]:
		room.add_theme_constant_override(side, 18)
	for side: String in ["margin_top", "margin_bottom"]:
		room.add_theme_constant_override(side, _FADE)
	_scroll.add_child(room)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", _GAP)
	room.add_child(list)
	list.add_child(_make_tile(Dumps.SURPRISE))
	var grid := GridContainer.new()
	grid.columns = _COLUMNS
	grid.add_theme_constant_override("h_separation", _GAP)
	grid.add_theme_constant_override("v_separation", _GAP)
	list.add_child(grid)
	for dump: int in Dumps.ALL.size():
		grid.add_child(_make_tile(dump))


func _prepare() -> void:
	_has_picked = false
	_count.text = "%d of %d" % [Settings.star_count(), Dumps.ALL.size() * 3]
	for dump: int in _tiles:
		_tiles[dump].disabled = not Story.is_open(dump)
		_tiles[dump].set_current(dump == Story.next_dump())
	_show_current.call_deferred()


func _entering() -> Array[Control]:
	var found: Array[Control] = []
	found.assign(_tiles.values())
	return found


func _show_current() -> void:
	_scroll.scroll_vertical = 0
	_scroll.ensure_control_visible(_tiles[Story.next_dump()])


func _pick(dump: int) -> void:
	if _has_picked:
		return
	_has_picked = true
	_tiles[dump].hop()
	picked.emit(dump)


func _make_tile(dump: int) -> PanelDumpTile:
	var tile := PanelDumpTile.create(dump, _toys.get_texture())
	tile.pressed.connect(_pick.bind(dump))
	_tiles[dump] = tile
	return tile


## Tiles melt into the paper at the top and bottom of the list, which hints that there are more.
func _make_fade(is_top: bool) -> Control:
	var paint := Gradient.new()
	paint.colors = [PAPER, Color(PAPER, 0.0)] as PackedColorArray
	var picture := GradientTexture2D.new()
	picture.gradient = paint
	picture.width = 4
	picture.height = 32
	picture.fill_from = Vector2(0, 0 if is_top else 1)
	picture.fill_to = Vector2(0, 1 if is_top else 0)
	var fade := TextureRect.new()
	fade.texture = picture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.custom_minimum_size.y = _FADE
	fade.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if is_top else Control.SIZE_SHRINK_END
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fade


func _make_count() -> Control:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 14)
	var star := TextureRect.new()
	star.texture = preload("res://game/ui/icons/panel_icon_star.svg")
	star.self_modulate = Color("ffb400")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.custom_minimum_size = Vector2(60, 60)
	line.add_child(star)
	_count.theme_type_variation = &"DarkLabel"
	_count.add_theme_font_size_override("font_size", 50)
	line.add_child(_count)
	return line
