class_name ResultCard
extends ColorRect
## The end of a pile: the card slides in, the stars slam into place and the numbers count up.

const _WON := Color("6ff0ff")
const _LOST := Color("ff9f6b")
const _SHINE: ShaderMaterial = preload("res://game/ui/results/hud_shine.tres")
const _CREAM := Color("fff4df")
const _INK := Color("131a33")
const _PLAY: Texture2D = preload("res://game/ui/icons/hud_icon_play.svg")
const _HOME: Texture2D = preload("res://game/ui/icons/hud_icon_home.svg")
const _BUTTONS_AT: float = 0.65
const _STATS_AT: float = 0.6
const _STARS_AT: float = 0.75
const _STAR_GAP: float = 0.42
## The crew only have something to say if there is this much room under the card.
const _LEAST_ROOM: float = 230.0
const _MOST_ROOM: float = 440.0

## Loaded with the game, so that Clause never holds up the results.
var _faces: Array[Texture2D] = CaptainTalk.faces_of(&"clause")
var _landed: int = 0
var _shake: float = 0.0

@onready var _centre: Control = %ResultCentre
@onready var _title: PopText = %ResultTitle
@onready var _talk: CaptainTalk = %ResultTalk
@onready var _note: Label = %ResultText
@onready var _picture: ResultPicture = %ResultPicture
@onready var _rays: UiRays = %ResultRays
@onready var _confetti: UiConfetti = %ResultConfetti
@onready var _stars: Array[ResultStar] = [%StarCore, %StarTaps, %StarToilet]
@onready var _buttons: Array[Button] = [%Next, %ReplayAgain, %HomeAgain]


func _ready() -> void:
	set_process(false)
	for star: ResultStar in _stars:
		star.landed.connect(_on_star_landed)


## New stars is how many were earned for the first time, and missing is how many are still to get.
## Going home makes the big button lead to the ship. Line is what one of the crew says about it.
func present(
		run: LevelRun, stars: Array[bool], biggest_group: int, has_next: bool, is_going_home: bool,
		new_stars: int, missing: int, line: Dictionary
) -> void:
	var is_perfect: bool = stars.count(true) == 3
	_title.colour = _WON if run.won else _LOST
	_note.text = _describe(run, stars.count(true), new_stars, missing)
	_pick_main_button(has_next or is_going_home)
	_buttons[0].text = "Take it home" if is_going_home else "Next pile"
	(_buttons[0].get_node("Icon") as TextureRect).texture = _HOME if is_going_home else _PLAY
	_buttons[2].visible = not is_going_home
	_picture.start(run.won, run.treasure_saved)
	_rays.visible = run.won
	_rays.colour = Color("ffa52e") if is_perfect else Color("7f8dff")
	_slide_in()
	_title.pop("Core out!" if run.won else "Core stuck!", 190 if run.won else 170, 0.3)
	var shown: int = 0
	for i: int in 3:
		if stars[i]:
			_stars[i].slam(_STARS_AT + shown * _STAR_GAP)
			shown += 1
		else:
			_stars[i].miss()
	var after: float = _STARS_AT + shown * _STAR_GAP
	# The words would give the stars away if they came first.
	if run.won:
		_note.modulate.a = 0.0
		create_tween().tween_property(_note, "modulate:a", 1.0, 0.25).set_delay(after)
	(%StatTaps as ResultStat).count_to(run.taps_left, _STATS_AT)
	(%StatChain as ResultStat).count_to(run.best_chain, _STATS_AT + 0.15)
	(%StatGroup as ResultStat).count_to(biggest_group, _STATS_AT + 0.3)
	_show_buttons()
	_let_someone_talk.call_deferred(line, after + 0.35)
	var cheer: Tween = create_tween()
	cheer.tween_interval(0.25)
	cheer.tween_callback(Sound.win if run.won else Sound.lose)
	if is_perfect:
		cheer.tween_interval(after - 0.25)
		cheer.tween_callback(_celebrate)


func _let_someone_talk(line: Dictionary, wait: float) -> void:
	var card: Control = _centre.get_child(0)
	var room: float = size.y - card.position.y - card.size.y
	if room < _LEAST_ROOM:
		return
	_talk.offset_top = -minf(room, _MOST_ROOM)
	_talk.say(line.words, line.mood, wait, line.who)


func _describe(run: LevelRun, count: int, new_stars: int, missing: int) -> String:
	if not run.won:
		return "%s. So close!\nAnother go?" % ("Nothing left to match" if run.taps_left > 0 else "Out of taps")
	if count == 3:
		return "Perfect! All three stars!"
	if missing == 0:
		return "You have all three stars here!"
	if new_stars > 0:
		return "New star!" if new_stars == 1 else "%d new stars!" % new_stars
	return "Nice work! %d more star%s to get" % [missing, "" if missing == 1 else "s"]


func _pick_main_button(can_go_on: bool) -> void:
	_buttons[0].visible = can_go_on
	_buttons[0].theme_type_variation = &"HudGoButton"
	_buttons[1].theme_type_variation = &"HudButton" if can_go_on else &"HudGoButton"
	(_buttons[1].get_node("Icon") as Control).modulate = _CREAM if can_go_on else _INK
	_buttons[0 if can_go_on else 1].material = _SHINE


func _slide_in() -> void:
	show()
	modulate.a = 0.0
	_centre.position.y = size.y * 0.7
	var slide: Tween = create_tween().set_parallel()
	slide.tween_property(self, "modulate:a", 1.0, 0.25)
	slide.tween_property(_centre, "position:y", 0.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Buttons arrive a little late, so that a stray tap on the pile cannot press them.
func _show_buttons() -> void:
	for i: int in _buttons.size():
		var button: Button = _buttons[i]
		button.disabled = true
		button.modulate.a = 0.0
		var come: Tween = create_tween()
		come.tween_interval(_BUTTONS_AT + i * 0.08)
		come.tween_callback(button.set_disabled.bind(false))
		come.tween_property(button, "modulate:a", 1.0, 0.1)
		come.parallel().tween_property(button, "scale", Vector2.ONE, 0.35).from(Vector2.ONE * 0.6) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _on_star_landed(at: Vector2) -> void:
	_landed += 1
	Sound.star(_landed)
	if Settings.vibration_on:
		Input.vibrate_handheld(18 + 8 * _landed)
	_shake = 10.0 + 6.0 * _landed
	set_process(true)
	var gold: Array[Color] = [Color("ffe36b"), Color("ffb52e"), Color("ff8a2b")]
	_confetti.burst(at - _confetti.global_position, 16 + 6 * _landed, 900.0, gold)


func _celebrate() -> void:
	_confetti.cannons(150)
	_confetti.rain(90)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 60.0)
	_centre.position.x = randf_range(-_shake, _shake)
	set_process(_shake > 0.0)
