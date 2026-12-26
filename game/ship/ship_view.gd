class_name ShipView
extends RefCounted
## Where everything on the ship is, and the sums that turn it into places on the screen.
## A view is a Vector3: the spot on the ship's front in the middle of the screen (x and y),
## and how many metres one pixel covers (z).

## The eye never moves, or the pictures of the rooms would no longer line up. It looks along -Z.
const EYE := Vector3(0, 9, 16)
## Everything that has to fit on the screen, with the bottom left corner first. All of these are in metres.
const WHOLE := Rect2(-3.2, -0.4, 6.4, 7.6)
const HULL := Rect2(-3.1, -0.35, 6.2, 7.5)
const ROOMS: Dictionary[StringName, Rect2] = {
	&"bridge": Rect2(-1.9, 4.6, 3.8, 2.2),
	&"lounge": Rect2(-2.7, 2.3, 3.2, 2.2),
	&"bathroom": Rect2(0.6, 2.3, 2.1, 2.2),
	&"engine": Rect2(-2.7, 0.0, 3.4, 2.2),
	&"office": Rect2(0.8, 0.0, 1.9, 2.2),
}
## The room pictures are 360 pixels a metre, so coming any closer would blur them.
const CLOSEST: float = 1.0 / 360.0
const _NEAR: float = 0.5
const _FAR: float = 4000.0
## A tap this close to a room still counts, so the gaps between rooms are not dead.
const _REACH: float = 0.06


## The closest view that shows all of a place inside a free part of the screen.
static func fit(place: Rect2, free: Rect2, screen: Vector2) -> Vector3:
	var scale: float = maxf(maxf(place.size.x / free.size.x, place.size.y / free.size.y), CLOSEST)
	var off: Vector2 = (free.get_center() - screen / 2.0) * scale
	var middle: Vector2 = place.get_center()
	return Vector3(middle.x - off.x, middle.y + off.y, scale)


## Turns and stretches a camera to show this view, without moving the eye.
static func aim(camera: Camera3D, view: Vector3, screen: Vector2) -> void:
	var shrink: float = _NEAR / EYE.z
	camera.position = EYE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.set_frustum(
		screen.y * view.z * shrink, Vector2(view.x - EYE.x, view.y - EYE.y) * shrink, _NEAR, _FAR
	)


## The pixel where a place on the ship shows.
static func to_screen(at: Vector3, view: Vector3, screen: Vector2) -> Vector2:
	var closer: float = EYE.z / (EYE.z - at.z)
	var flat := Vector2(EYE.x + (at.x - EYE.x) * closer, EYE.y + (at.y - EYE.y) * closer)
	return screen / 2.0 + Vector2(flat.x - view.x, view.y - flat.y) / view.z


## The spot on the ship's front under a finger.
static func to_ship(finger: Vector2, view: Vector3, screen: Vector2) -> Vector2:
	var off: Vector2 = (finger - screen / 2.0) * view.z
	return Vector2(view.x + off.x, view.y - off.y)


## The room at a spot on the front, or nothing for the hull and the sky.
static func room_at(spot: Vector2) -> StringName:
	for room: StringName in ROOMS:
		if ROOMS[room].grow(_REACH).has_point(spot):
			return room
	return &""


## Moves a card away from the front, and makes it larger so that it still looks the same from the eye.
static func pushed_back(place: Rect2, z: float) -> Rect2:
	var larger: float = (EYE.z - z) / EYE.z
	var eye := Vector2(EYE.x, EYE.y)
	return Rect2(eye + (place.position - eye) * larger, place.size * larger)
