class_name SafeArea
extends RefCounted
## Keeps things clear of the camera hole and the rounded corners of a phone.


## Sets all four margins to this edge and whatever the phone needs on top. Returns left, top, right and bottom.
static func fit(margins: MarginContainer, edge: float) -> Vector4:
	var clear: Vector4 = Vector4.ONE * edge + gaps(margins.get_viewport())
	margins.add_theme_constant_override("margin_left", int(clear.x))
	margins.add_theme_constant_override("margin_top", int(clear.y))
	margins.add_theme_constant_override("margin_right", int(clear.z))
	margins.add_theme_constant_override("margin_bottom", int(clear.w))
	return clear


## How far the phone reaches in from the left, top, right and bottom. Nothing on a computer.
static func gaps(view: Viewport) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	return between(
		Rect2(DisplayServer.get_display_safe_area()), DisplayServer.window_get_size(), view.get_visible_rect().size.x)


## The gaps around a safe area of a window, counted in the pixels of a picture this wide.
static func between(safe: Rect2, window: Vector2, width: float) -> Vector4:
	return Vector4(safe.position.x, safe.position.y, window.x - safe.end.x, window.y - safe.end.y) * width / window.x
