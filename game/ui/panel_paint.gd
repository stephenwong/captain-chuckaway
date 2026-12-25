class_name PanelPaint
extends RefCounted
## Makes the rounded boxes that the menus are drawn with.

## The boxes made so far, so that redrawing does not make them again.
static var _made: Dictionary[Array, StyleBoxFlat] = {}


## Lip is how many pixels of a second colour show along the bottom.
static func box(colour: Color, radius: int, lip: int = 0, lip_colour := Color.BLACK) -> StyleBoxFlat:
	var key: Array = [colour, radius, lip, lip_colour]
	if key in _made:
		return _made[key]
	var paint := StyleBoxFlat.new()
	paint.bg_color = colour
	paint.set_corner_radius_all(radius)
	paint.corner_detail = 14
	paint.border_width_bottom = lip
	paint.border_color = lip_colour
	_made[key] = paint
	return paint
