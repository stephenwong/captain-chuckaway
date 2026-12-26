class_name PullArrow
extends Node3D
## Shows which way the core will be pulled, and how hard, while a group is pressed.

const _SHORTEST: float = 1.0
const _LONGEST: float = 2.4
const _SPRING: float = 0.4

@export var colour := Color(1.0, 1.0, 1.0, 0.9)

var _paint: ShaderMaterial
var _growth: Tween


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hide()
	# White gets cool blue between its stripes, and gold gets a deeper gold.
	var is_white: bool = colour.s < 0.1
	# Above the faint copies of the core and hatch, which are also drawn through everything.
	_paint = HeroLooks.paint("arrow", {
		&"colour": colour,
		&"under": Color("8fb4ff") if is_white else Color(colour * 0.85, 1.0).lerp(Color("ff7a00"), 0.45),
	}, 10)
	var sheet := QuadMesh.new()
	sheet.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	HeroLooks.show(self, sheet, _paint)


## Hides the arrow when there is no pull.
func point(from: Vector3, pull: Vector3) -> void:
	visible = not pull.is_zero_approx()
	if not visible:
		return
	var along: Vector3 = pull.normalized()
	var side: Vector3 = along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
	transform = Transform3D(Basis(side, along, side.cross(along)), from)
	_paint.set_shader_parameter(&"reach", lerpf(_SHORTEST, _LONGEST, minf(pull.length() / Pull.STRENGTH, 1.0)))
	_spring_out()


func _spring_out() -> void:
	if _growth != null:
		_growth.kill()
	_growth = create_tween()
	_growth.tween_method(_grow, 0.15, 1.0, _SPRING).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _grow(size: float) -> void:
	_paint.set_shader_parameter(&"grown", size)
