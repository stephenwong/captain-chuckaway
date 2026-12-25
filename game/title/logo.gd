class_name TitleLogo
extends Node3D
## The game's name in puffy 3D letters. They bounce in one by one, then bob and shine.

## How big the whole logo is, in metres, before it is scaled.
const SIZE := Vector2(6.1, 3.2)

const _MODELS: PackedScene = preload("res://game/title/logo.glb")
const _PAINT: Shader = preload("res://game/title/letters.gdshader")
const _FIRST_WORD: int = 7
const _BETWEEN: float = 0.055
const _BOUNCE: float = 0.75
const _START: float = -0.45
## The first frames can be slow to draw. Counting them as short keeps the entrance whole.
const _LONGEST_FRAME: float = 0.05
const _SHINE_EVERY: float = 5.5
## A ripple runs through the letters this often.
const _RIPPLE_EVERY: float = 5.5

var _letters: Array[Node3D] = []
var _homes: Array[Transform3D] = []
var _paints: Array[ShaderMaterial] = []
var _age: float = _START
var _is_whole: bool = false


func _ready() -> void:
	_paints = [
		_paint(Color("ff4777"), Color("dc0040")),
		_paint(Color("ffae00"), Color("ff3a00")),
	]
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("f4f9ff")
	snow.roughness = 0.75
	snow.emission_enabled = true
	snow.emission = Color("8fb2ff")
	snow.emission_energy_multiplier = 0.28
	snow.rim_enabled = true
	snow.rim = 0.4
	var models: Node = _MODELS.instantiate()
	add_child(models)
	for i: int in models.get_child_count():
		var letter := models.get_child(i) as MeshInstance3D
		letter.material_override = _paints[0 if i < _FIRST_WORD else 1]
		var drift := letter.get_child(0) as MeshInstance3D
		drift.material_override = snow
		_letters.append(letter)
		_homes.append(letter.transform)
	apply_festive()
	_process(0.0)


func _process(delta: float) -> void:
	_age += minf(delta, _LONGEST_FRAME)
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter("shine", fmod(maxf(_age - 1.8, 0.0), _SHINE_EVERY) * 7.0 - 5.0)
	for i: int in _letters.size():
		var since: float = _age - i * _BETWEEN
		var grown: float = 1.0 if _is_whole else _spring(since / _BOUNCE)
		var ripple: float = fmod(maxf(since - 3.0, 0.0), _RIPPLE_EVERY)
		var hop: float = sin(minf(ripple / 0.45, 1.0) * PI) * 0.12 if since > 3.0 else 0.0
		var home: Transform3D = _homes[i]
		var lift := Vector3(0.0, hop + sin(_age * 1.6 + i * 0.7) * 0.014 + (1.0 - grown) * 0.9, 0.0)
		var lean: float = (1.0 - grown) * (0.9 if i % 2 == 0 else -0.9)
		_letters[i].transform = Transform3D(
			home.basis * Basis(Vector3.BACK, lean).scaled(Vector3.ONE * maxf(grown, 0.001)),
			home.origin + lift)
		# The snow lands a moment after its letter.
		var landed: float = maxf(_spring((since - 0.55) / _BOUNCE), 0.001)
		_letters[i].get_child(0).set(&"scale", Vector3.ONE * landed)


## Skips the bouncing in, because the start-up picture already shows every letter.
func start_whole() -> void:
	_is_whole = true


## Puts snow on the letters or takes it off, to match the Festive switch.
func apply_festive() -> void:
	for letter: Node3D in _letters:
		(letter.get_child(0) as MeshInstance3D).visible = Settings.festive_on


## Goes from 0 to 1, a little past it and back, like jelly.
func _spring(part: float) -> float:
	if part <= 0.0:
		return 0.0
	return 1.0 - exp(-6.0 * part) * cos(part * 9.5) if part < 1.4 else 1.0


func _paint(top: Color, bottom: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = _PAINT
	paint.set_shader_parameter("face_top", top)
	paint.set_shader_parameter("face_bottom", bottom)
	return paint
