class_name PullArrow
extends Node3D
## Shows which way the core will be pulled, and how hard, while a group is pressed.

const _COLOUR := Color(1.0, 1.0, 1.0, 0.9)
const _SHORTEST: float = 0.7
const _LONGEST: float = 2.2
const _HEAD: float = 0.45

var _shaft := MeshInstance3D.new()
var _head := MeshInstance3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()
	var paint: StandardMaterial3D = Effects.glow(_COLOUR, true)
	# Above the faint copies of the core and hatch, which are also drawn through everything.
	paint.render_priority = 2
	var rod := CylinderMesh.new()
	rod.top_radius = 0.08
	rod.bottom_radius = 0.08
	rod.height = 1.0
	rod.material = paint
	_shaft.mesh = rod
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.24
	cone.height = _HEAD
	cone.material = paint
	_head.mesh = cone
	add_child(_shaft)
	add_child(_head)


## Hides the arrow when there is no pull.
func point(from: Vector3, pull: Vector3) -> void:
	visible = not pull.is_zero_approx()
	if not visible:
		return
	var length: float = lerpf(_SHORTEST, _LONGEST, minf(pull.length() / Pull.STRENGTH, 1.0)) - _HEAD
	_shaft.scale.y = length
	_shaft.position.y = length / 2.0
	_head.position.y = length + _HEAD / 2.0
	var along: Vector3 = pull.normalized()
	var side: Vector3 = along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	transform = Transform3D(Basis(side, along, side.cross(along)), from)
