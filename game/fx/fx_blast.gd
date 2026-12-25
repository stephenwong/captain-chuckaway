class_name FxBlast
extends Node3D
## One blast: things spiral into a black hole, which then lets go in a flash, rings, sparks and
## toy bits. The same parts, set up differently, make every other burst in the game.

signal done(blast: FxBlast)
## A black hole just let go.
signal released(blast: FxBlast)

const _FLARE: Shader = preload("res://game/fx/flare.gdshader")
const _LIFE: float = 1.4

var lens: FxLens
## How many pieces went into its black hole. 0 for every other kind of burst.
var size: int = 0
var _age: float = 0.0
var _life: float = _LIFE
var _release: float = 0.0
var _is_released: bool = false
var _hole: float = 0.0
var _force: float = 0.0
var _tint := Color.WHITE
var _light_power: float = 0.0
var _chips: FxSwarm = FxSwarm.create(FxSwarm.CHIPS, &"chip")
var _extra: FxSwarm = FxSwarm.create(FxSwarm.CHIPS, &"plank")
var _more: FxSwarm = FxSwarm.create(FxSwarm.CHIPS, &"spring")
var _puffs: FxSwarm = FxSwarm.create(FxSwarm.PUFFS, &"ball", 2)
var _fire: FxSwarm = FxSwarm.create(FxSwarm.PUFFS, &"ball", 3)
var _inflow: FxSwarm = FxSwarm.create(FxSwarm.SPARKS, &"streak", 4)
var _sparks: FxSwarm = FxSwarm.create(FxSwarm.SPARKS, &"streak", 5)
var _embers: FxSwarm = FxSwarm.create(FxSwarm.SPARKS, &"streak", 5)
var _flare := MeshInstance3D.new()
var _flare_paint := ShaderMaterial.new()
var _light := OmniLight3D.new()


func _init() -> void:
	for swarm: FxSwarm in _swarms():
		add_child(swarm)
	var card := QuadMesh.new()
	card.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	_flare_paint.shader = _FLARE
	_flare_paint.render_priority = 6
	card.material = _flare_paint
	_flare.mesh = card
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flare)
	_light.shadow_enabled = false
	add_child(_light)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		done.emit(self)
		return
	_show_age()


## How strong a blast is, from 0 for three pieces to 1.5.
static func force_of(pieces: int, chain: int) -> float:
	return clampf((pieces - 3) / 8.0 + 0.12 * (chain - 1), 0.0, 1.5)


## A group of junk collapses. Three is a neat pop, six a proper bang and ten is outrageous.
func implode(kind: String, colour: Color, pieces: int, chain: int) -> void:
	_force = force_of(pieces, chain)
	_tint = _lit(colour)
	_begin(0.12 + 0.04 * _force, _LIFE)
	size = pieces
	_hole = 0.3 + 0.38 * _force
	_shine(colour, 2.7 + 2.2 * _force, 1.0 + 0.2 * _force, 1.0 + minf(chain - 1 + floorf(_force), 2.0), 0.5)
	_light_power = 7.0 + 9.0 * _force
	_flare_paint.set_shader_parameter(&"gathering", 0.25)
	_inflow.dress(_inflow_look(colour, _release * 1.15))
	_sparks.dress(_spark_look(colour, 18.0 + 62.0 * _force, 9.0 + 7.0 * _force))
	_throw(_chips, &"chip", _chip_look(colour), 22.0 + 50.0 * _force)
	var extras: Array = FxKinds.extras(kind)
	for index: int in mini(extras.size(), 2):
		var amount: float = (18.0 + 40.0 * _force) if index == 0 else (5.0 + 8.0 * _force)
		_throw([_extra, _more][index], extras[index][0], extras[index][1], amount)
	_smoke(colour, FxKinds.is_fiery(kind))
	_glow_on(8.0 + 34.0 * _force)


## Only the light and streaks that rush together before a collapse.
func gather(colour: Color, pieces: int, time: float, hole: float = 0.0) -> void:
	_force = force_of(pieces, 1)
	_tint = _lit(colour)
	_begin(time, time)
	_hole = hole
	_shine(colour, 1.6 + 1.4 * _force, 0.0, 0.0, 0.5)
	_light_power = 5.0 + 6.0 * _force
	_inflow.dress(_inflow_look(colour, time * 1.1))


## Junk is jolted: dust rolls out over the floor.
func quake(colour: Color) -> void:
	_force = 0.5
	_tint = _lit(colour)
	_begin(0.0, _LIFE)
	_shine(colour, 3.0, 0.0, 0.0, 0.5)
	_light_power = 0.0
	_puffs.dress({
		"amount": 60.0, "speed": 7.0, "size": 1.1, "life": 1.1, "strength": 0.5, "start": 1.7, "nearer": 3.0,
		"young": colour.lightened(0.4),
		"old": colour, "flat_out": 1.0, "power": 1.0, "rise": 1.1,
	})


## A burst without a black hole: sparks and rings, with bits of a shape if one is given.
func burst(colour: Color, force: float, shape: StringName = &"", look: Dictionary = {}) -> void:
	_force = force
	_tint = _lit(colour)
	_begin(0.0, _LIFE)
	_shine(colour, 2.2 + 2.2 * force, 0.7 + 0.4 * force, 2.0, 0.55)
	_light_power = 6.0 + 6.0 * force
	_sparks.dress(_spark_look(colour, 24.0 + 40.0 * force, 8.0 + 6.0 * force))
	if shape:
		_throw(_extra, shape, look, 24.0 + 34.0 * force)


## The end of a won game: the biggest flash there is, and party paper everywhere.
func celebrate(colour: Color, life: float) -> void:
	_force = 1.6
	_tint = _lit(colour)
	_begin(0.0, life)
	_shine(colour, 8.0, 1.5, 3.0, 0.8)
	_light_power = 20.0
	_glow_on(110.0)
	_sparks.dress(_spark_look(colour, 128.0, 19.0))
	_sparks.dress({"life": 1.1, "lift": 0.7, "width": 0.06})
	var paper: Dictionary = {
		"speed": 30.0, "gravity": 7.5, "drag": 3.6, "sway": 0.3, "spin": 7.0, "lift": 1.1, "size": 1.8,
		"glow": 0.45, "roughness": 0.5, "life": life * 1.05, "many_colours": 1.0, "along": 0.0,
	}
	_throw(_extra, &"paper", paper, 260.0, 1.0)
	_throw(_more, &"star", paper.merged({"speed": 24.0, "size": 1.5, "drag": 3.0}, true), 60.0, 1.0)
	_throw(_chips, &"chip", _chip_look(colour).merged({"speed": 22.0, "lift": 1.0, "many_colours": 1.0}, true), 70.0)


## Goes straight to the moment when everything is on show.
func skip_to_release() -> void:
	_age = _release


## The same hue at full brightness, because dark light looks like dirt.
func _lit(colour: Color) -> Color:
	return Color.from_hsv(colour.h, minf(colour.s, 0.86), 1.0)


func _begin(release: float, life: float) -> void:
	_age = 0.0
	_life = life
	_release = release
	_is_released = false
	size = 0
	_hole = 0.0
	for swarm: FxSwarm in _swarms():
		swarm.hide()
	# It may have been used before, and must not show its old self for a frame.
	_flare_paint.set_shader_parameter(&"age", -1.0)
	_light.light_energy = 0.0


func _swarms() -> Array[FxSwarm]:
	return [_chips, _extra, _more, _puffs, _fire, _inflow, _sparks, _embers]


func _throw(swarm: FxSwarm, shape: StringName, look: Dictionary, amount: float, push: float = -1.0) -> void:
	# Settings from the last blast must not leak into this one.
	swarm.dress({"along": 0.0, "sway": 0.0, "many_colours": 0.0, "nearer": 1.6})
	swarm.dress(look, shape)
	var harder: float = push if push > 0.0 else 1.05 + 0.6 * _force
	swarm.dress({"amount": amount, "speed": look.speed * harder, "start": 0.3 + 0.5 * _force})


func _chip_look(colour: Color) -> Dictionary:
	return {
		"speed": 7.5, "gravity": 14.0, "drag": 1.3, "spin": 12.0, "lift": 0.5, "size": 1.25 + 0.35 * _force,
		"glow": 0.28, "roughness": 0.3, "life": 1.1,
		"shade_a": colour, "shade_b": colour.lightened(0.35), "shade_c": colour.darkened(0.3),
	}


func _spark_look(colour: Color, amount: float, speed: float) -> Dictionary:
	return {
		"amount": amount, "speed": speed, "life": 0.55 + 0.3 * _force, "gravity": 7.0, "drag": 2.6,
		"tail": 0.075, "width": 0.05 + 0.015 * _force, "tint": _lit(colour), "power": 2.6, "lift": 0.25,
		"inward": 0.0,
	}


func _inflow_look(colour: Color, time: float) -> Dictionary:
	return {
		"amount": 24.0 + 50.0 * _force, "inward": 1.8 + 1.6 * _force, "life": time, "swirl": 3.6,
		"tail": 0.2, "width": 0.045, "tint": _lit(colour), "power": 2.4, "lift": 0.0,
	}


func _smoke(colour: Color, is_fiery: bool) -> void:
	_puffs.dress({
		"amount": 9.0 + 12.0 * _force, "speed": 5.0 + 5.0 * _force, "size": 0.55 + 0.4 * _force, "life": 0.75,
		"strength": 0.34, "rise": 0.6, "start": 0.1, "nearer": 1.2,
		"young": colour.lightened(0.65), "old": colour.lightened(0.3), "flat_out": 0.0, "power": 1.0,
	})
	if is_fiery:
		_fire.dress({
			"amount": 26.0 + 34.0 * _force, "speed": 9.0 + 9.0 * _force, "size": 0.7 + 0.4 * _force, "life": 0.62, "flat_out": 0.0,
			"rise": 2.6, "strength": 0.9, "young": Color("ffd27a"), "old": Color("f0330f"), "power": 1.6,
		})


## Embers that hang about and float upwards after the rest is over.
func _glow_on(amount: float) -> void:
	_embers.dress({
		"amount": amount, "speed": 6.0 + 4.0 * _force, "life": 1.25, "gravity": -3.2, "drag": 2.4, "tail": 0.035,
		"width": 0.04, "tint": _tint, "power": 2.2, "lift": 0.4, "inward": 0.0,
	})


func _shine(colour: Color, reach: float, heat: float, rings: float, ring_time: float) -> void:
	for pair: Array in [["tint", _lit(colour)], ["reach", reach], ["heat", heat], ["rings", rings],
			["ring_time", ring_time], ["gathering", 0.8], ["release", _release], ["seed", randf() * TAU]]:
		_flare_paint.set_shader_parameter(pair[0], pair[1])
	_light.light_color = _lit(colour)
	_light.omni_range = 3.0 + reach


func _show_age() -> void:
	var since: float = _age - _release
	_flare_paint.set_shader_parameter(&"age", _age)
	_inflow.show_age(_age)
	for swarm: FxSwarm in [_chips, _extra, _more, _puffs, _fire, _sparks, _embers]:
		swarm.show_age(since)
	_light.light_energy = _light_power * (exp(-since * 7.0) if since > 0.0 else 0.25)
	if since >= 0.0 and not _is_released:
		_is_released = true
		if size > 0:
			released.emit(self)
	if lens != null:
		lens.show_blast(self, _hole_now(), _age * 26.0, _tint, since, _force)


## The hole snaps open, and shuts just as it lets go.
func _hole_now() -> float:
	if _hole <= 0.0:
		return 0.0
	var opened: float = 1.0 - pow(1.0 - clampf(_age / (_release * 0.75), 0.0, 1.0), 3.0)
	return _hole * opened * (1.0 - smoothstep(_release * 0.72, _release, _age))
