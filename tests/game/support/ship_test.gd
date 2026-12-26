class_name ShipTest
extends GameTest
## What tests of the ship share: a ship with some cores home, and ways to move around in it.


func before_each() -> void:
	Settings.seen_help = true
	Settings.heard = ["first"]


## Saves some beaten dumps, and a golden toilet in the first of them.
func _save_cores(count: int, has_toilet: bool = false) -> void:
	Settings.stars.clear()
	beat(range(count))
	if has_toilet and count > 0:
		beat([0], true)


func _open_ship(size: Vector2i = SHORT_PHONE) -> Ship:
	Settings.save()
	var ship: Ship = open_screen(Curtain.SHIP, size)
	await wait_process_frames(3)
	return ship


## Taps the middle of a room, wherever it is on the screen now.
func _tap_room(ship: Ship, room: StringName) -> void:
	var middle: Vector2 = ShipView.ROOMS[room].get_center()
	tap(ship, ShipView.to_screen(Vector3(middle.x, middle.y, 0), ship._view, ship._screen()))


func _back(ship: Ship) -> void:
	ship.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _end_slide(ship: Ship) -> void:
	if ship._slide != null:
		ship._slide.custom_step(1.0)


func _level_of(ship: Ship, room: StringName) -> int:
	return ship._rooms[room]._level
