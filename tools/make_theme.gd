extends SceneTree
## Builds game/ui/theme/theme.tres and its shiny box pictures. Run: godot --headless --path . -s tools/make_theme.gd

const INK := Color("131a33")
const PAPER := Color("fff4df")
const _STATES: Array[String] = ["", "_hover", "_pressed", "_focus", "_hover_pressed"]
const _OUT: String = "res://game/ui/theme/"
## The empty edge around each box picture, where its soft shadow is drawn.
const _SHADOW: int = 14
const _BOX: String = """<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">
<defs><linearGradient id="f" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="#{top}"/><stop offset="1" stop-color="#{base}"/></linearGradient></defs>
{shadow}
<rect x="14" y="14" width="{bw}" height="{bh}" rx="{r}" fill="#{lip}"/>
<rect x="14" y="{fy}" width="{bw}" height="{fh}" rx="{r}" fill="url(#f)"/>
<rect x="17" y="{gy}" width="{gw}" height="{gh}" rx="{gr}" fill="none" stroke="#ffffff" stroke-opacity="{shine}" stroke-width="4"/>
</svg>"""

var _theme := Theme.new()


func _init() -> void:
	var body := FontVariation.new()
	body.base_font = load("res://game/fonts/fredoka.ttf")
	body.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	var loud: Font = load("res://game/fonts/lilita-one.ttf")
	_theme.default_font = body
	_theme.default_font_size = 46
	_add_flat_types(body, loud)
	_button("HudButton", Color("4258a6"), PAPER, 50, 40)
	_button("HudGoButton", Color("54cf5d"), INK, 62, 46)
	_button("RoundButton", Color("4258a6"), PAPER, 50, 60)
	_theme.set_font("font", "HudGoButton", loud)
	_panel("HudPaper", _box("paper", Color("fff1d6"), 50, 14, 0.9), 24, 14)
	_panel("HotPanel", _box("hot", Color("ff5a4f"), 50, 14, 0.35), 24, 14)
	_panel("TilePanel", _box("tile", Color("f1dab0"), 34, 0, 0.5, 1.0, false), 16)
	_panel("HudGlass", _box("glass", Color("1b2550"), 44, 0, 0.16, 0.8, false), 26)
	print(ResourceSaver.save(_theme, _OUT + "theme.tres"))
	quit()


## The plain types that every menu shares. Menus restyle copies of these, so they stay flat boxes.
func _add_flat_types(body: Font, loud: Font) -> void:
	_flat_button("Button", Color("3d50a0"), PAPER, 52, 44)
	_flat_button("PlayButton", Color("ffb52e"), INK, 92, 60)
	_flat_button("GoButton", Color("54cf5d"), INK, 60, 48)
	_theme.set_font("font", "PlayButton", loud)
	_label("Label", body, 46, PAPER, 0)
	_label("LoudLabel", loud, 120, PAPER, 26)
	_label("SmallLabel", body, 36, Color("a9b6e8"), 0)
	_label("DarkLabel", body, 46, INK, 0)
	_flat_panel("PanelContainer", _flat_box(Color("1f2a52"), 56, Color.TRANSPARENT, 40))
	_flat_panel("PaperPanel", _flat_box(PAPER, 52, Color("d8c7a4"), 24))
	_flat_panel("GlassPanel", _flat_box(Color(0.12, 0.16, 0.33, 0.72), 44, Color.TRANSPARENT, 26))


func _flat_box(colour: Color, radius: int, lip: Color, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(radius)
	box.corner_detail = 14
	box.anti_aliasing_size = 1.5
	box.content_margin_left = pad + 12
	box.content_margin_right = pad + 12
	box.content_margin_top = pad - 8
	box.content_margin_bottom = pad - 8
	if lip.a > 0.0:
		box.border_width_bottom = 14
		box.border_color = lip
		box.content_margin_bottom = pad + 6
	return box


func _flat_panel(type: String, box: StyleBoxFlat) -> void:
	if type != "PanelContainer":
		_theme.set_type_variation(type, "PanelContainer")
	_theme.set_stylebox("panel", type, box)


func _flat_button(type: String, colour: Color, ink: Color, size: int, radius: int) -> void:
	if type != "Button":
		_theme.set_type_variation(type, "Button")
	var up: StyleBoxFlat = _flat_box(colour, radius, colour.darkened(0.28), 28)
	var off := Color(colour, 0.35)
	_theme.set_stylebox("normal", type, up)
	_theme.set_stylebox("hover", type, up)
	_theme.set_stylebox("pressed", type, _flat_box(colour.darkened(0.08), radius, colour.darkened(0.34), 28))
	_theme.set_stylebox("disabled", type, _flat_box(off, radius, Color(colour.darkened(0.28), 0.35), 28))
	_theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state: String in _STATES:
		_theme.set_color("font%s_color" % state, type, ink)
	_theme.set_color("font_disabled_color", type, Color(ink, 0.5))
	_theme.set_font_size("font_size", type, size)


## Draws a rounded box with a lighter top, a thin bright edge, a darker lip below and a soft shadow.
func _box(file: String, base: Color, radius: int, lip: int, shine: float, solid: float = 1.0, has_shadow: bool = true) -> StyleBoxTexture:
	var side: int = radius * 2 + 12
	var tall: int = side + lip + 24
	var shadow: String = ""
	for i: int in 14:
		var grow: int = 10 - i
		shadow += "<rect x='%d' y='%d' width='%d' height='%d' rx='%d' fill='#060918' fill-opacity='0.026'/>" % [
			_SHADOW - grow, _SHADOW - grow + 9, side + grow * 2, tall + grow * 2 - 6, maxi(radius + grow, 0)]
	# The shaded side is richer as well as darker, so that it never looks grey.
	var side_colour: Color = base.darkened(0.3)
	side_colour.s = maxf(side_colour.s, minf(side_colour.s * 1.9, 0.5))
	var svg: String = _BOX.format({
		"w": side + _SHADOW * 2, "h": tall + _SHADOW * 2 + 6, "bw": side, "bh": tall, "r": radius,
		"fy": _SHADOW, "fh": tall - lip, "gy": _SHADOW + 3, "gw": side - 6, "gh": tall - lip - 6,
		"gr": radius - 3, "top": base.lightened(0.16).to_html(false), "base": base.to_html(false),
		"lip": side_colour.to_html(false), "shine": shine, "shadow": shadow if has_shadow else "",
	})
	var image := Image.new()
	image.load_svg_from_string(svg)
	var texture := ImageTexture.create_from_image(image)
	var path: String = _OUT + "hud_box_%s.res" % file
	ResourceSaver.save(texture, path, ResourceSaver.FLAG_COMPRESS)
	texture.take_over_path(path)
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.modulate_color = Color(1, 1, 1, solid)
	box.set_texture_margin_all(_SHADOW + radius)
	box.texture_margin_bottom = _SHADOW + 6 + radius + lip
	box.set_expand_margin_all(_SHADOW)
	box.expand_margin_bottom = _SHADOW + 6
	return box


func _panel(type: String, box: StyleBoxTexture, pad: int, lip: int = 0) -> void:
	_theme.set_type_variation(type, "PanelContainer")
	_pad(box, pad + 8, pad - 4)
	box.content_margin_bottom += lip
	_theme.set_stylebox("panel", type, box)


func _button(type: String, colour: Color, ink: Color, size: int, radius: int) -> void:
	_theme.set_type_variation(type, "Button")
	var file: String = type.to_snake_case()
	var up: StyleBoxTexture = _box(file, colour, radius, 14, 0.4)
	_pad(up, 36, 14)
	up.content_margin_bottom = 28
	var down: StyleBoxTexture = _box(file + "_down", colour.darkened(0.12), radius, 5, 0.2)
	_pad(down, 36, 20)
	down.content_margin_bottom = 22
	var off: StyleBoxTexture = up.duplicate()
	off.modulate_color = Color(1, 1, 1, 0.55)
	_theme.set_stylebox("normal", type, up)
	_theme.set_stylebox("hover", type, up)
	_theme.set_stylebox("pressed", type, down)
	_theme.set_stylebox("disabled", type, off)
	_theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state: String in _STATES:
		_theme.set_color("font%s_color" % state, type, ink)
		_theme.set_color("icon%s_color" % ("_normal" if state == "" else state), type, ink)
	_theme.set_color("font_disabled_color", type, Color(ink, 0.6))
	_theme.set_color("icon_disabled_color", type, Color(ink, 0.6))
	_theme.set_font_size("font_size", type, size)
	_theme.set_constant("h_separation", type, 22)
	_theme.set_constant("icon_max_width", type, int(size * 1.05))


func _pad(box: StyleBoxTexture, sides: int, ends: int) -> void:
	box.content_margin_left = sides
	box.content_margin_right = sides
	box.content_margin_top = ends
	box.content_margin_bottom = ends


func _label(type: String, font: Font, size: int, colour: Color, outline: int) -> void:
	if type != "Label":
		_theme.set_type_variation(type, "Label")
	_theme.set_font("font", type, font)
	_theme.set_font_size("font_size", type, size)
	_theme.set_color("font_color", type, colour)
	_theme.set_color("font_outline_color", type, INK)
	_theme.set_constant("outline_size", type, outline)
