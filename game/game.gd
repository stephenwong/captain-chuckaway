class_name Game
extends Node3D
## Practice mode. Runs each turn: tap a group, let the pile settle, set off chains, then
## check for a win or a loss.

enum State { FILLING, READY, IMPLODING, SETTLING, LAST_FALL, OVER }

const TAPS: int = 8
const _FILL_START: float = 1.0
const _FILL_LIMIT: float = 4.0

## Kept when the scene restarts, so the same pile can be played again. 0 picks a new one.
static var pile_seed: int = 0

var state: State = State.FILLING
var run := LevelRun.new(TAPS)
## Groups that can be tapped, as lists of piece IDs.
var groups: Array[Array] = []

var _clusters: Array[Array] = []
var _pressed: Array = []
## Pieces in groups that were there before the last implosion. They do not go off by themselves.
var _waiting: Array[int] = []
## Why the latest chain step went off, in plain words.
var _chain_reason: String = ""
var _waited: float = 0.0
## Turns in a row that began with a low core and no group that could help it.
var _stuck_turns: int = 0
## Rescues tried since the last tap.
var _rescues: int = 0
## True from a rescue until the player has been shown the match it made.
var _is_rescuing: bool = false
var _speed := FrameTimes.new()

@onready var pile: Pile = %Pile
@onready var camera: ViewCamera = %Camera
@onready var effects: Effects = %Effects
@onready var hud: Hud = %Hud
@onready var _arrow: PullArrow = %PullArrow
@onready var _implosion: Implosion = %Implosion
@onready var _finale: Finale = %Finale


func _ready() -> void:
	if pile_seed == 0:
		pile_seed = randi_range(1, 999999)
	camera.touched.connect(_on_touched)
	camera.dragged.connect(_press.bind([]))
	camera.tapped.connect(_on_tapped)
	_implosion.blasted.connect(effects.blast)
	_implosion.finished.connect(_on_imploded)
	_finale.finished.connect(_on_finale_finished)
	hud.same_pressed.connect(_restart.bind(false))
	hud.new_pressed.connect(_restart.bind(true))
	hud.shake_toggled.connect(_toggle_shake)
	hud.vibration_toggled.connect(_toggle_vibration)
	hud.show_comfort(Effects.shake_on, Effects.vibration_on)
	hud.show_taps(run.taps_left)
	pile.fill(pile_seed)


func _process(_delta: float) -> void:
	_speed.add(Time.get_ticks_usec())


func _physics_process(delta: float) -> void:
	_waited += delta
	if state != State.OVER and pile.core.is_out():
		run.core_out()
		_win()
	match state:
		State.FILLING:
			if (_waited > _FILL_START and pile.is_still()) or _waited > _FILL_LIMIT:
				_find_groups()
				_next_turn(0.0)
		State.SETTLING:
			if LevelRun.is_settled(pile.is_still(), _waited):
				_resolve(0.0)
		State.LAST_FALL:
			if pile.core.is_still() or _waited >= LevelRun.LAST_TAP_LIMIT:
				_resolve(_waited)


## Uses a tap to implode a group.
func tap(group: Array) -> void:
	if state != State.READY or group not in groups:
		return
	_speed = FrameTimes.new()
	run.tap()
	_rescues = 0
	_is_rescuing = false
	hud.show_taps(run.taps_left)
	hud.hide_banner()
	_implode([group])


func _implode(chosen: Array[Array]) -> void:
	state = State.IMPLODING
	_pressed = []
	_arrow.hide()
	_waiting.clear()
	for group: Array in groups:
		if group not in chosen:
			_waiting.append_array(group)
	for body: JunkBody in pile.pieces():
		body.show_look(JunkBody.Look.DULL)
	_implosion.start(chosen)
	effects.implosion_started(run.chain)


func _on_imploded(biggest: int) -> void:
	effects.implosion_finished(biggest, run.chain)
	if run.chain > 1:
		hud.show_chain(run.chain, _chain_reason)
	_settle()


func _settle() -> void:
	state = State.SETTLING
	_waited = 0.0


## Fell for is the time already spent waiting for the core after the last tap.
func _resolve(fell_for: float) -> void:
	_find_groups()
	var fresh: Array[Array] = Groups.chaining(groups, _waiting)
	if not fresh.is_empty():
		run.chain_on()
		_chain_reason = _describe(fresh)
		_implode(fresh)
		return
	_next_turn(fell_for)


func _next_turn(fell_for: float) -> void:
	match run.after_settling(not groups.is_empty(), not pile.core.is_still(), fell_for):
		LevelRun.Next.TAP:
			if _rescue():
				return
			_show_rescue()
			state = State.READY
			_log_speed("turn")
		LevelRun.Next.SHAKE:
			_shake_pile()
		LevelRun.Next.MATCH_AND_SHAKE:
			pile.convert_pieces(Groups.last_resort(pile.kinds(), pile.nearest_to_core()))
			_shake_pile()
		LevelRun.Next.WAIT:
			state = State.LAST_FALL
			_waited = 0.0
		LevelRun.Next.LOST:
			state = State.OVER
			_log_speed("turn")
			_show_result()


## Names the biggest of the new groups, such as "4 crates came together!".
func _describe(fresh: Array[Array]) -> String:
	var biggest: Array = fresh[0]
	for group: Array in fresh:
		if group.size() > biggest.size():
			biggest = group
	return "%d %ss came together!" % [biggest.size(), pile.pick(biggest)[0].type.name.to_lower()]


## Gives a free match over the hatch once a low core has been stuck for long enough.
func _rescue() -> bool:
	var core: Vector3 = pile.core.position
	if not Rescue.is_low(core) or groups.any(func(group: Array) -> bool:
			return Rescue.helps(core, pile.places(group))):
		_stuck_turns = 0
		return false
	_stuck_turns += 1
	if _stuck_turns < Rescue.STUCK_TURNS:
		return false
	var changes: Dictionary[int, int] = Rescue.pick(core, pile.all_places(), pile.kinds(), pile.touching())
	if changes.is_empty():
		return false
	_rescues += 1
	# If this makes no useful match, try again as soon as the pile settles.
	_stuck_turns = Rescue.STUCK_TURNS - 1 if _rescues < Rescue.MAX_TRIES else 0
	pile.convert_pieces(changes)
	_is_rescuing = true
	# The match is for the player to tap, so nothing goes off by itself.
	_waiting.assign(pile.kinds().keys())
	_log("rescue")
	_settle()
	return true


## Points out the match a rescue made. Says nothing if it did not make one.
func _show_rescue() -> void:
	if not _is_rescuing:
		return
	_is_rescuing = false
	for group: Array in groups:
		if Rescue.helps(pile.core.position, pile.places(group)):
			var bodies: Array[JunkBody] = pile.pick(group)
			for body: JunkBody in bodies:
				body.flash()
			hud.show_rescue(bodies[0].type.name.to_lower())
			effects.rescue_made()
			return


## Nothing can be tapped, so jolt the pile for free until something can.
func _shake_pile() -> void:
	hud.show_message("No groups left. Shaking the pile!")
	pile.jolt()
	# Whatever the shake forms is for the player to tap, so none of it goes off by itself.
	_waiting.assign(pile.kinds().keys())
	effects.pile_shaken()
	_settle()


func _win() -> void:
	state = State.OVER
	_implosion.cancel()
	_arrow.hide()
	_log_speed("turn")
	_speed = FrameTimes.new()
	hud.hide_play()
	_finale.play()


func _on_finale_finished() -> void:
	_log_speed("finale")
	_show_result()


func _show_result() -> void:
	_log("over seed=%d won=%s taps=%d best_chain=%d" % [pile_seed, run.won, run.taps_left, run.best_chain])
	hud.show_result(run)


func _find_groups() -> void:
	_clusters = Groups.find(pile.kinds(), pile.touching())
	groups = Groups.tappable(_clusters)
	_show_groups()


func _show_groups() -> void:
	var ready_ids: Array = []
	for group: Array in groups:
		ready_ids.append_array(group)
	for body: JunkBody in pile.pieces():
		if body.id in _pressed:
			body.show_look(JunkBody.Look.CHOSEN)
		elif body.id in ready_ids:
			body.show_look(JunkBody.Look.READY)
		else:
			body.show_look(JunkBody.Look.DULL)


func _on_touched(piece: JunkBody) -> void:
	_press(_find_cluster(groups, piece))


func _on_tapped(piece: JunkBody) -> void:
	var chosen: Array = _pressed
	_press([])
	if state != State.READY:
		return
	if not chosen.is_empty():
		tap(chosen)
	else:
		_explain(_find_cluster(_clusters, piece))


func _press(group: Array) -> void:
	if state == State.READY and group != _pressed:
		_pressed = group
		_show_groups()
		_arrow.point(pile.core.position, Pull.on_core(pile.core.position, pile.places(group)) if group else Vector3.ZERO)


## Shows why a dull piece cannot go off yet.
func _explain(cluster: Array) -> void:
	var more: int = Groups.missing(cluster)
	if cluster.is_empty() or more == 0:
		return
	for body: JunkBody in pile.pick(cluster):
		body.wobble()
	hud.show_message("Needs %d more matching piece%s touching" % [more, "" if more == 1 else "s"])


func _find_cluster(among: Array[Array], piece: JunkBody) -> Array:
	if piece != null:
		for cluster: Array in among:
			if piece.id in cluster:
				return cluster
	return []


func _restart(with_new_pile: bool) -> void:
	if with_new_pile:
		pile_seed = 0
	get_tree().reload_current_scene()


func _toggle_shake() -> void:
	Effects.shake_on = not Effects.shake_on
	hud.show_comfort(Effects.shake_on, Effects.vibration_on)


func _toggle_vibration() -> void:
	Effects.vibration_on = not Effects.vibration_on
	hud.show_comfort(Effects.shake_on, Effects.vibration_on)


func _log_speed(what: String) -> void:
	_log("%s fps=%.1f slowest_ms=%.1f chain=%d core=%.1f pieces=%d" % [
		what, _speed.lowest_average(), _speed.slowest_ms, run.chain,
		pile.core.position.y, pile.pieces().size()
	])


## Read over adb at the phone gates.
func _log(text: String) -> void:
	if OS.is_debug_build() and OS.has_feature("mobile"):
		print(text)
