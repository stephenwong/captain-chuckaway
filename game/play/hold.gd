class_name Hold
extends Node3D
## The box that holds the pile: walls, a floor sloping to the hatch, and the grate over it.

const HALF_WIDTH: float = 2.0
const RIM: float = 6.0
const HATCH_HALF: float = 0.85
## How far the floor slopes down to the hatch, in metres.
const SLOPE: float = 0.7

var _look := HoldLook.new()

@onready var _pile := get_node_or_null(^"%Pile") as Pile


func _ready() -> void:
	# The floor is four slabs around a square hole.
	var width: float = HALF_WIDTH - HATCH_HALF
	var middle: float = HATCH_HALF + width / 2.0
	for side: float in [-1.0, 1.0]:
		_add_box(Layers.HOLD, Vector3(width, 0.4, HALF_WIDTH * 2.0), Vector3(side * middle, -0.2, 0))
		_add_box(Layers.HOLD, Vector3(HATCH_HALF * 2.0, 0.4, width), Vector3(0, -0.2, side * middle))
		_add_box(Layers.HOLD, Vector3(1, 24, 6), Vector3(side * (HALF_WIDTH + 0.5), 12, 0))
		_add_box(Layers.HOLD, Vector3(6, 24, 1), Vector3(0, 12, side * (HALF_WIDTH + 0.5)))
	for side: int in 4:
		_add_ramp(Basis(Vector3.UP, side * PI / 2.0))
	var opening: float = HATCH_HALF * 2.0
	# Junk rests on the grate. Cores pass through it.
	_add_box(Layers.GRATE, Vector3(opening, 0.4, opening), Vector3(0, -0.2, 0))
	add_child(_look)


func _process(_delta: float) -> void:
	# The rescue pod docks on a side that is only known once the pile has been filled.
	if _pile != null and _pile.beam != null:
		open_door(int(signf(_pile.beam.position.x)), _pile.beam.position.y)
		set_process(false)


## Makes the hatch glow more as the core comes down to it, from 0 to 1.
func set_core_near(amount: float) -> void:
	_look.set_core_near(amount)


## The core just fell through the hatch.
func core_passed() -> void:
	_look.core_passed()


## Puts the Christmas lights up or takes them down, to match the setting.
func apply_festive() -> void:
	_look.apply_festive()


## Cuts a docking door for the rescue pod in the left (-1) or right (1) wall. 0 closes it.
func open_door(side: int, height: float) -> void:
	_look.open_door(side, height)


## A wedge along one wall, high at the wall and level with the floor at the hatch.
func _add_ramp(turn: Basis) -> void:
	var points := PackedVector3Array()
	for corner: Vector3 in [
		Vector3(-HATCH_HALF, 0, HATCH_HALF), Vector3(HATCH_HALF, 0, HATCH_HALF),
		Vector3(HALF_WIDTH, 0, HALF_WIDTH), Vector3(-HALF_WIDTH, 0, HALF_WIDTH),
		Vector3(HALF_WIDTH, SLOPE, HALF_WIDTH), Vector3(-HALF_WIDTH, SLOPE, HALF_WIDTH)
	]:
		points.append(turn * corner)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = points
	_add_body(Layers.HOLD, wedge, Vector3.ZERO)


func _add_box(layer: int, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_add_body(layer, box, at)


func _add_body(layer: int, shape: Shape3D, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	body.add_child(collider)
	add_child(body)
