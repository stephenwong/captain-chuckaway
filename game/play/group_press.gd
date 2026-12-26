class_name GroupPress
extends Node
## The finger on the pile: lights up the group under it, points where that would pull the core, and explains a
## tap that cannot do anything. Game decides what a tap does.

## The finger let go of a group that can be tapped.
signal chosen(group: Array)

## Only true while a turn is waiting for a tap. Game sets it.
var is_open: bool = false

## Groups that can be tapped, and every cluster of matching pieces, as lists of piece IDs.
var _groups: Array[Array] = []
var _clusters: Array[Array] = []
var _pressed: Array = []

@onready var _pile: Pile = %Pile
@onready var _camera: ViewCamera = %Camera
@onready var _hud: Hud = %Hud
@onready var _arrow: PullArrow = %PullArrow
@onready var _treasure_arrow: PullArrow = %TreasureArrow


func _ready() -> void:
	_camera.touched.connect(touch)
	_camera.dragged.connect(press.bind([]))
	_camera.tapped.connect(_on_tapped)


## Shows which pieces can be tapped now.
func show_groups(groups: Array[Array], clusters: Array[Array]) -> void:
	_groups = groups
	_clusters = clusters
	_light_up()


## A finger came down on this piece, or on nothing.
func touch(piece: JunkBody) -> void:
	press(_find_cluster(_groups, piece))


func press(group: Array) -> void:
	if is_open and group != _pressed:
		_pressed = group
		_light_up()
		_pile.dim(not group.is_empty())
		_point(_arrow, _pile.core, group)
		_point(_treasure_arrow, _pile.treasure, group)
		_hud.show_group(group.size(), _pile.kind_of(group) if group else "")
		if group:
			Sound.press(group.size())
		else:
			Sound.release()


## Forgets the finger at once, because the group is on its way out or the dump is over.
func clear() -> void:
	_pressed = []
	_arrow.hide()
	_treasure_arrow.hide()


func _on_tapped(piece: JunkBody) -> void:
	var group: Array = _pressed
	press([])
	if not is_open:
		return
	if not group.is_empty():
		chosen.emit(group)
	elif _camera.touched_ball() != null:
		_explain_ball(_camera.touched_ball())
	else:
		_explain(_find_cluster(_clusters, piece))


func _light_up() -> void:
	var ready_ids: Array = []
	for group: Array in _groups:
		ready_ids.append_array(group)
	for body: JunkBody in _pile.pieces():
		if body.id in _pressed:
			body.show_look(JunkBody.Look.CHOSEN)
		elif body.id in ready_ids:
			body.show_look(JunkBody.Look.READY)
		else:
			body.show_look(JunkBody.Look.DULL)


func _point(arrow: PullArrow, ball: Core, group: Array) -> void:
	if ball == null or ball.has_left or group.is_empty():
		arrow.hide()
	else:
		arrow.point(ball.position, ball.pull_from(_pile.places(group)))


## New players tap the shiny things first, so tell them what to do instead.
func _explain_ball(ball: Core) -> void:
	Sound.refuse()
	_hud.show_message("Tap bright junk below it to pull it down" if ball == _pile.core
			else "Tap bright junk near the beam to pull it")


## Shows why a dull piece cannot go off yet.
func _explain(cluster: Array) -> void:
	var more: int = Groups.missing(cluster)
	if cluster.is_empty() or more == 0:
		return
	for body: JunkBody in _pile.pick(cluster):
		body.wobble()
	Sound.refuse()
	_hud.show_message("Just %d %s%s. You need 3 touching!" % [
		cluster.size(), _pile.kind_of(cluster), "" if cluster.size() == 1 else "s"])


func _find_cluster(among: Array[Array], piece: JunkBody) -> Array:
	if piece != null:
		for cluster: Array in among:
			if piece.id in cluster:
				return cluster
	return []
