class_name Hud
extends Control
## Buttons, gauges, score and next-piece preview. Reports presses, decides nothing.

signal drop_pressed
signal spin_pressed
signal tip_pressed
signal view_pressed
signal restart_pressed
signal crushing_toggled
signal shake_toggled
signal vibration_toggled

const _FULL_COLOUR := Color("ff9f43")

## How full a layer must be to crush right now. It drops during a chain.
var target: float = TurnRules.CRUSH_POINT

var _gauges: Array[ProgressBar] = []
var _glowing: Array[bool] = []
var _shown_scrap: int = 0
var _race: Tween
var _pop: Tween

@onready var _margins: MarginContainer = %Margins
@onready var _drop: Button = %Drop
@onready var _next_name: Label = %NextName
@onready var _next_model: Node3D = %NextModel
@onready var _next_view: SubViewport = %NextView
@onready var _score: Label = %Score
@onready var _crushing: Button = %Crushing
@onready var _chain_marker: Label = %ChainMarker
@onready var _warning: Label = %Warning
@onready var _menu: Control = %Menu
@onready var _shake: Button = %Shake
@onready var _vibration: Button = %Vibration
@onready var _results: Control = %Results


func _ready() -> void:
	_drop.pressed.connect(drop_pressed.emit)
	(%Spin as Button).pressed.connect(spin_pressed.emit)
	(%Tip as Button).pressed.connect(tip_pressed.emit)
	(%View as Button).pressed.connect(view_pressed.emit)
	(%Restart as Button).pressed.connect(restart_pressed.emit)
	(%PlayAgain as Button).pressed.connect(restart_pressed.emit)
	(%OpenMenu as Button).pressed.connect(_menu.show)
	(%CloseMenu as Button).pressed.connect(_menu.hide)
	_shake.pressed.connect(shake_toggled.emit)
	_vibration.pressed.connect(vibration_toggled.emit)
	_crushing.pressed.connect(crushing_toggled.emit)
	_crushing.visible = OS.is_debug_build()
	for layer: int in Fill.LAYERS:
		_add_gauge()
	get_viewport().size_changed.connect(_avoid_notches)
	_avoid_notches()


func show_next(type: JunkType) -> void:
	_next_name.text = "Next: " + type.name
	for old: Node in _next_model.get_children():
		old.free()
	type.add_meshes(_next_model)
	_next_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Nearly full layers pulse, to build anticipation.
func _process(_delta: float) -> void:
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 110.0)
	for layer: int in _gauges.size():
		if _glowing[layer]:
			_gauges[layer].modulate = Color.WHITE.lerp(_FULL_COLOUR, pulse)


func show_score(score: RunScore) -> void:
	_fly_scrap(score.scrap - _shown_scrap)
	if _race != null:
		_race.kill()
	_race = create_tween()
	_race.tween_method(_set_scrap, _shown_scrap, score.scrap, 0.5).set_delay(0.35)
	if score.chain > 1:
		_pop_chain_marker(score.chain)


## A bar is full at the target. The number is how much of the layer is really filled.
func show_fills(fills: Array[float], new_target: float) -> void:
	target = new_target
	for layer: int in fills.size():
		var gauge: ProgressBar = _gauges[layer]
		gauge.max_value = target
		gauge.value = fills[layer]
		var is_full: bool = fills[layer] >= target
		_glowing[layer] = fills[layer] >= Feedback.NEARLY_FULL and not is_full
		gauge.modulate = _FULL_COLOUR if is_full else Color.WHITE
		(gauge.get_child(1) as ColorRect).visible = target == TurnRules.CRUSH_POINT
		(gauge.get_child(0) as Label).text = "%d%%" % floori(fills[layer] * 100.0)


func show_crushing(is_on: bool) -> void:
	_crushing.text = "Crush on" if is_on else "Crush off"


func show_comfort(shake_on: bool, vibration_on: bool) -> void:
	_shake.text = "Shake on" if shake_on else "Shake off"
	_vibration.text = "Vibration on" if vibration_on else "Vibration off"


func show_warning(is_on: bool) -> void:
	_warning.visible = is_on


func show_results(score: RunScore, best_scrap: int, is_new_best: bool) -> void:
	(%ResultText as Label).text = "Scrap %d\nBest chain x%d\nBest score %d" % [
		score.scrap, score.best_chain, best_scrap
	]
	(%NewBest as Label).visible = is_new_best
	_warning.hide()
	_menu.hide()
	_results.show()
	# Fading in leaves a moment to see what overflowed, and stops a stray tap restarting.
	_results.modulate.a = 0.0
	var play_again: Button = %PlayAgain
	play_again.disabled = true
	var fade: Tween = create_tween()
	fade.tween_property(_results, "modulate:a", 1.0, 0.4).set_delay(0.6)
	fade.tween_callback(func() -> void: play_again.disabled = false)


func set_can_drop(can_drop: bool) -> void:
	_drop.disabled = not can_drop


func _set_scrap(amount: int) -> void:
	_shown_scrap = amount
	_score.text = "Scrap %d" % amount


func _fly_scrap(gained: int) -> void:
	var label := Label.new()
	label.text = "+%d" % gained
	label.add_theme_font_size_override("font_size", 70)
	label.add_theme_color_override("font_color", _FULL_COLOUR)
	label.add_theme_constant_override("outline_size", 14)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.position = size * Vector2(0.42, 0.6)
	add_child(label)
	var flight: Tween = label.create_tween()
	flight.tween_property(label, "position", _score.global_position, 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_callback(label.queue_free)


func _pop_chain_marker(chain: int) -> void:
	_chain_marker.text = "x%d" % chain
	_chain_marker.pivot_offset = _chain_marker.size / 2.0
	_chain_marker.scale = Vector2.ONE * 0.4
	_chain_marker.modulate = Color.WHITE
	_chain_marker.show()
	if _pop != null:
		_pop.kill()
	_pop = create_tween()
	_pop.tween_property(_chain_marker, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(_chain_marker, "modulate:a", 0.0, 0.4).set_delay(0.5)
	_pop.tween_callback(_chain_marker.hide)


## The first layer is the lowest, so each new gauge goes on top.
func _add_gauge() -> void:
	var gauge := ProgressBar.new()
	gauge.custom_minimum_size = Vector2(110, 70)
	gauge.step = 0.0
	gauge.show_percentage = false
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	gauge.add_child(label)
	# Marks how full a layer must be to go off in a chain.
	var mark := ColorRect.new()
	mark.color = Color(_FULL_COLOUR, 0.8)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.anchor_left = TurnRules.CHAIN_POINT / TurnRules.CRUSH_POINT
	mark.anchor_right = mark.anchor_left
	mark.anchor_bottom = 1.0
	mark.offset_right = 4.0
	gauge.add_child(mark)
	%Gauges.add_child(gauge)
	%Gauges.move_child(gauge, 0)
	_gauges.append(gauge)
	_glowing.append(false)


func _avoid_notches() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var window := Vector2(DisplayServer.window_get_size())
	var to_canvas: float = get_viewport_rect().size.x / window.x
	var edge: int = 30
	_margins.add_theme_constant_override("margin_left", edge + int(safe.position.x * to_canvas))
	_margins.add_theme_constant_override("margin_top", edge + int(safe.position.y * to_canvas))
	_margins.add_theme_constant_override("margin_right", edge + int((window.x - safe.end.x) * to_canvas))
	_margins.add_theme_constant_override("margin_bottom", edge + int((window.y - safe.end.y) * to_canvas))
