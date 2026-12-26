class_name SettingsPanel
extends PanelSheet
## The music, sound, shake and other switches. Every change is saved at once.

## The name of each switch in Settings, then what the player sees.
const _SWITCHES: Array[Array] = [
	["music_on", "Music", preload("res://game/ui/icons/panel_icon_music.svg"), Color("2f6bff")],
	["sound_on", "Sound", preload("res://game/ui/icons/panel_icon_sound.svg"), Color("ff9a1f")],
	["shake_on", "Shake", preload("res://game/ui/icons/panel_icon_shake.svg"), Color("8b5cf0")],
	["vibration_on", "Vibration", preload("res://game/ui/icons/panel_icon_vibration.svg"), Color("1f9a5b")],
	["festive_on", "Festive", preload("res://game/ui/icons/panel_icon_festive.svg"), Color("ee4260")],
]
## In the order of Graphics.Level.
const _LEVELS: Array[String] = ["Low", "Medium", "High"]
const _BUTTON_HEIGHT: float = 150.0
const _LIGHT_UP: float = 0.1

var _toggles: Dictionary[String, ToggleRow] = {}
var _graphics: ChoiceRow = ChoiceRow.create(
	"Graphics", preload("res://game/ui/icons/panel_icon_graphics.svg"), Color("12a5b5"), _LEVELS)
var _reset := ToyButton.new()
var _confirm := HBoxContainer.new()
var _question := Label.new()


func _title() -> String:
	return "Settings"


func _build() -> void:
	for switch: Array in _SWITCHES:
		var row := ToggleRow.create(switch[1], switch[2], switch[3])
		row.toggled.connect(_on_switched.bind(switch[0]))
		_toggles[switch[0]] = row
		_rows.add_child(row)
	_graphics.picked.connect(_on_level_picked)
	_rows.add_child(_graphics)
	_build_reset()


func _prepare() -> void:
	var script: GDScript = Settings
	for key: String in _toggles:
		_toggles[key].set_on(script.get(key))
	_graphics.choose(Settings.graphics)
	_ask(false)


func _go_back() -> void:
	if _confirm.visible:
		Sound.ui_back()
		_ask(false)
		return
	super()


func _on_switched(is_on: bool, key: String) -> void:
	var script: GDScript = Settings
	script.set(key, is_on)
	Settings.save()
	Sound.apply_settings()
	match key:
		"festive_on":
			_apply_festive()
		"shake_on" when is_on:
			_shiver()
		"vibration_on" when is_on:
			ToyButton.buzz(120)


func _on_level_picked(level: int) -> void:
	Settings.graphics = level as Graphics.Level
	Settings.save()
	# The button lights up first, because a new level holds the picture up for a moment.
	get_tree().create_timer(_LIGHT_UP, true, false, true).timeout.connect(Graphics.apply.bind(get_tree()))


## Asks one part at a time, because nothing can be added to the scene during a propagate_call.
func _apply_festive() -> void:
	for part: Node in get_tree().root.find_children("*", "", true, false):
		if part.has_method(&"apply_festive"):
			part.call(&"apply_festive")


## Shows what the shake switch is for.
func _shiver() -> void:
	var shiver: Tween = create_tween().set_ignore_time_scale()
	for lean: float in [14.0, -12.0, 9.0, -6.0, 0.0]:
		shiver.tween_property(_sheet, "offset_transform_position", Vector2(lean, 0), 0.045)


func _build_reset() -> void:
	_question.theme_type_variation = &"DarkLabel"
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.add_theme_font_size_override("font_size", 40)
	_rows.add_child(_question)
	_reset.text = "Reset stars"
	_reset.custom_minimum_size.y = _BUTTON_HEIGHT
	_reset.pressed.connect(_ask.bind(true))
	_rows.add_child(_reset)
	_confirm.add_theme_constant_override("separation", 26)
	_confirm.add_child(_make_answer("Keep them", &"GoButton", _ask.bind(false)))
	_confirm.add_child(_make_answer("Reset", &"", _reset_stars))
	_rows.add_child(_confirm)


func _make_answer(words: String, look: StringName, action: Callable) -> ToyButton:
	var button := ToyButton.new()
	button.theme_type_variation = look
	button.text = words
	button.custom_minimum_size.y = _BUTTON_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button


## Swaps the reset button for a question, or back again.
func _ask(is_asking: bool) -> void:
	var stars: int = Settings.star_count()
	_reset.visible = not is_asking
	_confirm.visible = is_asking
	# The first chat is heard before any star is won.
	_reset.disabled = stars == 0 and Settings.heard.is_empty()
	_question.text = "You have %d star%s" % [stars, "" if stars == 1 else "s"]
	if is_asking:
		_question.text = "Lose all %d star%s for good?" % [stars, "" if stars == 1 else "s"]
		if stars == 0:
			_question.text = "Forget the crew's chats?"
	elif stars == 0:
		_question.text = "No stars yet. Go and win some!"


func _reset_stars() -> void:
	Settings.stars.clear()
	Settings.heard.clear()
	# The next player starts from the beginning, help included.
	Settings.seen_help = false
	Settings.save()
	_ask(false)
