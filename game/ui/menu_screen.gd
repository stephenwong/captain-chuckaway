class_name MenuScreen
extends Node3D
## What the title and the ship share: the big button, the smaller ones, the panels they open, and the way to a dump.

const _EDGE: float = 44.0

var _age: float = 0.0
## The panel on top of the screen, or null.
var _open: PanelSheet
var _is_leaving: bool = false
## True while how to play is shown on the way to a game, and not just to read it.
var _is_on_the_way: bool = false

@onready var _camera: Camera3D = %Camera
@onready var _margins: MarginContainer = %Margins
@onready var _top_bar: Control = %TopBar
@onready var _word: Label = %Word
@onready var _picker: DumpPicker = %DumpPicker
@onready var _help: HelpPanel = %HelpPanel
@onready var _settings: SettingsPanel = %SettingsPanel


## Everything here is moved once a frame, not by physics. It is set this early so that whatever a screen adds
## to itself starts out that way too.
func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Connects the buttons and the panels. Each screen connects its own big button.
func _set_up_menu() -> void:
	(%Dumps as Button).pressed.connect(_show_panel.bind(_picker))
	(%Surprise as Button).pressed.connect(_start.bind(Dumps.SURPRISE))
	(%Help as Button).pressed.connect(_show_panel.bind(_help))
	(%Settings as Button).pressed.connect(_show_panel.bind(_settings))
	_picker.picked.connect(_start)
	for panel: PanelSheet in [_picker, _help, _settings]:
		panel.closed.connect(_on_closed.bind(panel))
	_word.pivot_offset_ratio = Vector2.ONE * 0.5
	for button: Button in [%Dumps, %Surprise, %Help]:
		_lower_icon(button)


## Fits the screen to the phone, now and whenever its size changes.
func _keep_fitting() -> void:
	get_viewport().size_changed.connect(_fit)
	_margins.sort_children.connect(_fit_scene, CONNECT_DEFERRED)
	_fit()


func _fit() -> void:
	SafeArea.fit(_margins, _EDGE)
	_fit_scene()


## Each screen puts its own things around the buttons here.
func _fit_scene() -> void:
	pass


## Moves the time on. The word on the big button swells a little, over and over.
func _pulse(delta: float, amount: float) -> void:
	_age += minf(delta, 0.05)
	_word.scale = Vector2.ONE * (1.0 + sin(_age * 3.2) * amount)


func _show_stars() -> void:
	(%Stars as Label).text = "%d / %d" % [Settings.star_count(), Dumps.ALL.size() * 3]


## The shared button look is made for words, so an icon on top needs a little more room above it.
func _lower_icon(button: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_top += 14.0
		box.content_margin_bottom -= 6.0
		button.add_theme_stylebox_override(state, box)


## Starts the dump that comes next. The first ever time, it stops to explain the game before it goes on.
func _start_next() -> void:
	if Settings.seen_help:
		_start(Story.next_dump())
	else:
		_is_on_the_way = true
		_show_panel(_help)


func _start(dump: int) -> void:
	if _leave(Curtain.GAME):
		Game.choose(dump)


## Returns false if it is too soon to go.
func _leave(scene: String) -> bool:
	# The curtain ignores a new scene while it is still opening on this one.
	if _is_leaving or Curtain.is_running():
		return false
	_is_leaving = true
	Curtain.go(scene)
	return true


func _show_panel(panel: PanelSheet) -> void:
	if _open != null or _is_leaving:
		return
	_open = panel
	panel.open()


func _on_closed(panel: PanelSheet) -> void:
	if _open != panel:
		return
	_open = null
	_panel_closed()
	if panel == _help and _is_on_the_way:
		_start(Story.next_dump())


## Each screen catches up here with what a panel may have changed.
func _panel_closed() -> void:
	pass
