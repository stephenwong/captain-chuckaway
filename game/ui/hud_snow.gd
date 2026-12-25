class_name SnowCap
extends Control
## Snow lying along the top of a card when the festive switch is on.

## How far the snow rises above the card.
const _RISE: float = 11.0

@export var picture: Texture2D


func _ready() -> void:
	(get_parent() as Control).resized.connect(queue_redraw)
	apply_festive()


## Called for every node when the festive switch changes.
func apply_festive() -> void:
	visible = Settings.festive_on


func _draw() -> void:
	var card: Vector2 = (get_parent() as Control).size
	var tall: float = 84.0
	draw_texture_rect(picture, Rect2(-position - Vector2(0, _RISE), Vector2(card.x, tall)), false)
