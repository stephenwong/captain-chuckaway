class_name Game
extends Node3D
## Runs each turn: place a piece, let the pile settle, crush full layers, check the rim.

signal landed(type: JunkType, speed: float, at: Vector3)
signal measured(fills: Array[float])
signal crush_started(layers: Array[int])
signal crushed(layers: Array[int], pieces: Array[Dictionary], chain: int)

enum State { PLACING, FALLING, SETTLING, CRUSHING, CHECKING_RIM, GAME_OVER }

## Time for the crusher to slam shut before the junk is removed.
const CRUSH_PAUSE: float = 0.3
## Landing gently keeps the piece where the outline showed.
const _TOUCHDOWN_SPEED: float = 2.0
const _SWIPE_DISTANCE: float = 80.0
const _NO_FINGER: int = -1

## Debug setting, kept when the scene restarts. The gauges keep working when it is off.
static var crushing_on: bool = true
## Best score since the app opened. It is not saved.
static var best_scrap: int = 0

var bag: JunkBag
var score := RunScore.new()
var state: State = State.PLACING
var fills: Array[float] = []
var fill_ms: float = 0.0

var _finger: int = _NO_FINGER
var _finger_moves_piece: bool = false
var _swipe: float = 0.0
var _waited: float = 0.0
var _landed: bool = false
var _full_layers: Array[int] = []
var _doomed: Array[JunkBody] = []

@onready var hold: Hold = $Hold
@onready var pile: Pile = $Pile
@onready var held: HeldPiece = $Held
@onready var camera: ViewCamera = $Camera
@onready var hud: Hud = $Hud
@onready var feedback: Feedback = $Feedback


func _ready() -> void:
	bag = JunkBag.new(JunkType.load_all())
	hud.drop_pressed.connect(_drop)
	hud.spin_pressed.connect(_spin)
	hud.tip_pressed.connect(_tip)
	hud.view_pressed.connect(camera.toggle_top)
	hud.restart_pressed.connect(func() -> void: get_tree().reload_current_scene())
	hud.crushing_toggled.connect(_toggle_crushing)
	hud.shake_toggled.connect(_toggle_shake)
	hud.vibration_toggled.connect(_toggle_vibration)
	hud.show_crushing(crushing_on)
	hud.show_comfort(Feedback.shake_on, Feedback.vibration_on)
	_measure()
	_next_piece()


func _process(delta: float) -> void:
	hold.update_walls(camera.global_position)
	if state == State.FALLING and held.fall(delta):
		_touch_down()


func _physics_process(delta: float) -> void:
	match state:
		State.SETTLING:
			_wait_to_settle(delta)
		State.CRUSHING:
			_waited += delta
			if _waited >= CRUSH_PAUSE:
				_crush()
		State.CHECKING_RIM:
			_waited += delta
			_check_rim()


func start_settling() -> void:
	state = State.SETTLING
	_waited = 0.0
	_landed = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag and event.index == _finger:
		_on_drag(event)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and _finger == _NO_FINGER:
		_finger = event.index
		_finger_moves_piece = camera.is_over_hold(event.position)
		_swipe = 0.0
	elif not event.pressed and event.index == _finger:
		_finger = _NO_FINGER
		if _finger_moves_piece and state == State.PLACING:
			held.snap()


func _on_drag(event: InputEventScreenDrag) -> void:
	if _finger_moves_piece:
		if state == State.PLACING:
			held.slide(camera.drag_to_world(event.relative, held.position))
		return
	var before: float = absf(_swipe)
	_swipe += event.relative.x
	if before < _SWIPE_DISTANCE and absf(_swipe) >= _SWIPE_DISTANCE:
		# The scene turns the way the finger moves, so the camera goes the other way.
		camera.swing(-int(signf(_swipe)))
		_swipe = INF


func _spin() -> void:
	if state == State.PLACING:
		held.spin()


func _tip() -> void:
	if state == State.PLACING:
		held.tip(camera.view)


func _drop() -> void:
	if state != State.PLACING:
		return
	# Some junk may have crept since the last check, so refresh the gauges first.
	_measure()
	state = State.FALLING
	hud.set_can_drop(false)


func _touch_down() -> void:
	var body: JunkBody = pile.add(held.type, Transform3D(held.turn, held.position))
	body.linear_velocity = Vector3.DOWN * _TOUCHDOWN_SPEED
	held.hide()
	var bottom := Vector3.DOWN * held.type.half_size(held.turn).y
	landed.emit(held.type, held.fall_speed, held.position + bottom)
	start_settling()


func _wait_to_settle(delta: float) -> void:
	_waited += delta
	if not _landed and pile.has_landed():
		_landed = true
		_waited = 0.0
	if TurnRules.is_settled(_landed, pile.is_still(), _waited):
		_resolve()


func _resolve() -> void:
	_measure()
	if crushing_on and _start_crush():
		return
	score.end_chain()
	_show_fills()
	state = State.CHECKING_RIM
	_waited = 0.0
	_check_rim()


## Returns false when no layer is full, or when a full layer holds no object's centre.
func _start_crush() -> bool:
	_full_layers = TurnRules.full_layers(fills, score.chain)
	var bodies: Array[JunkBody] = pile.bodies()
	_doomed.clear()
	for i: int in TurnRules.in_layers(pile.heights(), _full_layers):
		_doomed.append(bodies[i])
	if _doomed.is_empty():
		return false
	state = State.CRUSHING
	_waited = 0.0
	crush_started.emit(_full_layers)
	return true


func _crush() -> void:
	var values: Array[int] = []
	var pieces: Array[Dictionary] = []
	for body: JunkBody in _doomed:
		values.append(body.type.value)
		pieces.append({"at": body.centre(), "colour": body.type.colour})
	pile.crush(_doomed)
	score.crush(values)
	hud.show_score(score)
	crushed.emit(_full_layers, pieces, score.chain)
	start_settling()


func _check_rim() -> void:
	match TurnRules.check_rim(pile.top(true), pile.top(false), pile.has_escapee(), _waited):
		TurnRules.Rim.CLEAR:
			_next_piece()
		TurnRules.Rim.OVERFLOW:
			_end_run()


func _end_run() -> void:
	state = State.GAME_OVER
	var is_new_best: bool = score.scrap > best_scrap
	best_scrap = maxi(best_scrap, score.scrap)
	hud.show_results(score, best_scrap, is_new_best)


func _next_piece() -> void:
	state = State.PLACING
	held.show_type(bag.draw())
	hud.show_next(bag.peek())
	hud.set_can_drop(true)


func _measure() -> void:
	var started: int = Time.get_ticks_usec()
	fills = Fill.measure(pile.solids())
	fill_ms = (Time.get_ticks_usec() - started) / 1000.0
	_show_fills()
	_show_warning()
	measured.emit(fills)
	if OS.is_debug_build() and OS.has_feature("mobile"):
		# Read over adb for the step 4 phone gate.
		print("fills=%s pieces=%d still=%s fill_ms=%.1f fps=%d chain=%d scrap=%d crushing=%s" % [
			fills, pile.bodies().size(), pile.is_still(), fill_ms,
			Engine.get_frames_per_second(), score.chain, score.scrap, crushing_on
		])


func _show_fills() -> void:
	hud.show_fills(fills, TurnRules.crush_point(score.chain))


func _show_warning() -> void:
	var is_high: bool = TurnRules.is_near_rim(maxf(pile.top(true), pile.top(false)))
	hold.show_warning(is_high)
	hud.show_warning(is_high)


func _toggle_shake() -> void:
	Feedback.shake_on = not Feedback.shake_on
	hud.show_comfort(Feedback.shake_on, Feedback.vibration_on)


func _toggle_vibration() -> void:
	Feedback.vibration_on = not Feedback.vibration_on
	hud.show_comfort(Feedback.shake_on, Feedback.vibration_on)


func _toggle_crushing() -> void:
	crushing_on = not crushing_on
	hud.show_crushing(crushing_on)
