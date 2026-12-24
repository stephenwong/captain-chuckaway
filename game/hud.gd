class_name Hud
extends Control
## Taps left, messages, menu and result. Reports presses, decides nothing.

signal same_pressed
signal new_pressed
signal shake_toggled
signal vibration_toggled

var _fade: Tween
var _banner_fade: Tween

@onready var _margins: MarginContainer = %Margins
@onready var _play: Control = %Play
@onready var _taps: Label = %Taps
@onready var _message: Label = %Message
@onready var _banner: Control = %Banner
@onready var _menu: Control = %Menu
@onready var _shake: Button = %Shake
@onready var _vibration: Button = %Vibration
@onready var _result: Control = %Result
@onready var _result_buttons: Array[Button] = [%SameAgain, %NewAgain]


func _ready() -> void:
	for button: Button in [%Same, %SameAgain]:
		button.pressed.connect(same_pressed.emit)
	for button: Button in [%New, %NewAgain]:
		button.pressed.connect(new_pressed.emit)
	(%OpenMenu as Button).pressed.connect(_menu.show)
	(%CloseMenu as Button).pressed.connect(_menu.hide)
	_shake.pressed.connect(shake_toggled.emit)
	_vibration.pressed.connect(vibration_toggled.emit)
	get_viewport().size_changed.connect(_avoid_notches)
	_avoid_notches()


func show_taps(left: int) -> void:
	_taps.text = "%d tap%s left" % [left, "" if left == 1 else "s"]


func show_message(text: String) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_message, "modulate:a", 0.0, 0.4).set_delay(1.6)


func show_chain(chain: int, reason: String) -> void:
	_show_banner("x%d" % chain, reason, 200)


## Kind is the name of the junk that is flashing.
func show_rescue(kind: String) -> void:
	_show_banner("Core stuck!", "Tap the flashing %ss" % kind, 130)


func hide_play() -> void:
	_play.hide()
	_menu.hide()


func show_comfort(shake_on: bool, vibration_on: bool) -> void:
	_shake.text = "Shake on" if shake_on else "Shake off"
	_vibration.text = "Vibration on" if vibration_on else "Vibration off"


func show_result(run: LevelRun) -> void:
	hide_play()
	var why: String = "Nothing left to match" if run.taps_left > 0 else "Out of taps"
	(%ResultTitle as Label).text = "Core out!" if run.won else "Core stuck!"
	(%ResultText as Label).text = "%s\nBest chain x%d" % [
		"Taps left %d" % run.taps_left if run.won else why, run.best_chain
	]
	# Fading in leaves a moment to see what happened, and stops a stray tap restarting.
	_result.modulate.a = 0.0
	_result.show()
	_set_result_buttons(false)
	var fade: Tween = create_tween()
	fade.tween_property(_result, "modulate:a", 1.0, 0.4).set_delay(0.5)
	fade.tween_callback(_set_result_buttons.bind(true))


func _set_result_buttons(can_press: bool) -> void:
	for button: Button in _result_buttons:
		button.disabled = not can_press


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


func hide_banner() -> void:
	if _banner_fade != null:
		_banner_fade.kill()
	_banner.modulate.a = 0.0


## Big text over the pile, for things that are easy to miss.
func _show_banner(title: String, reason: String, title_size: int) -> void:
	var label: Label = %BannerTitle
	label.text = title
	label.add_theme_font_size_override("font_size", title_size)
	(%BannerReason as Label).text = reason
	_banner.modulate.a = 1.0
	if _banner_fade != null:
		_banner_fade.kill()
	_banner_fade = create_tween()
	_banner_fade.tween_property(_banner, "modulate:a", 0.0, 0.5).set_delay(1.3)
