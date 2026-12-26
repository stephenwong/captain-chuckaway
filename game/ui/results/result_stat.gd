class_name ResultStat
extends PanelContainer
## A number on the results card that counts up.

@export var words: String = ""
## Written before the number, such as the x of a chain.
@export var before: String = ""

@onready var _number: Label = $Rows/Number


func _ready() -> void:
	($Rows/Words as Label).text = words
	_number.text = before + "0"
	resized.connect(func() -> void: pivot_offset = size / 2.0)


func count_to(value: int, delay: float) -> void:
	var count: Tween = create_tween()
	count.tween_interval(delay)
	count.tween_method(_write, 0, value, clampf(value * 0.06, 0.12, 0.6))
	count.tween_property(self, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 1.12) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _write(value: int) -> void:
	_number.text = before + str(value)
