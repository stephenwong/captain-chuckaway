class_name HeroLooks
extends RefCounted
## The models and paints of the core, the golden toilet and the pod. Each is made once and shared.

const FOLDER: String = "res://game/heroes/"
## The heroes are on their own picture layer, so their own lamps can leave them alone.
const LAYER: int = 2
const _STEEL := Color("1b2547")
const _CYAN := Color("4ff5e6")
const _TOILET: String = "res://game/junk/toilet.tres"
## The top of the toilet's tank.
const _HAT_AT := Vector3(-0.17, 0.575, -0.36)


## A new paint that uses one of the shaders in this folder.
static func paint(shader: String, settings: Dictionary[StringName, Variant] = {}, order: int = 0) -> ShaderMaterial:
	var fresh: ShaderMaterial = Looks.paint(FOLDER + shader + ".gdshader", order)
	for key: StringName in settings:
		fresh.set_shader_parameter(key, settings[key])
	return fresh


static func show(parent: Node3D, mesh: Mesh, look: Material, has_shadow: bool = false) -> MeshInstance3D:
	var model: MeshInstance3D = Looks.show(parent, mesh, look, has_shadow)
	model.layers = LAYER
	return model


## Something solid, with a mark that keeps its see-through copy away from the parts in plain sight.
static func show_solid(parent: Node3D, mesh: Mesh, look: ShaderMaterial, turns: bool = false) -> MeshInstance3D:
	look.next_pass = paint("seen_mark", {&"turns": float(turns)})
	return show(parent, mesh, look, true)


static func ball(radius: float) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 40
	mesh.rings = 20
	return mesh


static func square(size: float) -> Mesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	# It is turned to the player by its shader, so it can stick out any way.
	mesh.custom_aabb = AABB(Vector3.ONE * size * -0.5, Vector3.ONE * size)
	return mesh


## Three chunky rings around the core, with a glowing stud wherever two of them meet.
static func cage() -> Mesh:
	return Looks.mesh("heroes/cage", func() -> Mesh:
		var toy := ToyMesh.new().painted(_STEEL)
		for turn: Vector3 in [Vector3.ZERO, Vector3(90, 0, 0), Vector3(0, 0, 90)]:
			toy.at(Vector3.ZERO, turn).ring(0.492, 0.058)
		for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			toy.painted(_STEEL).at(way * 0.485).ball(0.086, 16)
			toy.painted(_CYAN, 1.0).at(way * 0.545).ball(0.034, 10)
		return toy.finish())


## The junk toilet's own model when it has one, so that the joke is clear.
static func toilet() -> Mesh:
	var shared: Mesh = load(_TOILET).get("model") as Mesh
	return shared if shared != null else Looks.mesh("heroes/toilet", _make_toilet)


static func santa_hat() -> Mesh:
	return Looks.mesh("heroes/hat", func() -> Mesh:
		var toy := ToyMesh.new()
		toy.painted(Color("e3202e"))
		toy.at(Vector3(0, 0.02, 0)).turned(PackedVector2Array([
			Vector2(0.2, 0), Vector2(0.19, 0.08), Vector2(0.13, 0.2), Vector2(0.09, 0.27), Vector2(0, 0.31)]))
		# The tip flops over to one side.
		toy.at(Vector3(0.055, 0.265, 0), Vector3(0, 0, -72)).turned(PackedVector2Array([
			Vector2(0.09, -0.06), Vector2(0.085, 0.03), Vector2(0.05, 0.13), Vector2(0, 0.18)]), 2, 20)
		toy.painted(Color("fffaf0"), 0.12)
		# Closed underneath, because the toilet rolls over.
		toy.at(Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.22, 1)).ball(0.21, 20)
		for i: int in 14:
			var turn: float = i * TAU / 14.0
			toy.at(Vector3(cos(turn) * 0.2, 0.03 + 0.008 * (i % 2), sin(turn) * 0.2)).ball(0.066, 10)
		toy.at(Vector3(0.235, 0.29, 0)).ball(0.078, 14)
		return toy.finish())


## Puts the hat on the tank of a golden toilet. See show_solid for what makes it solid.
static func wear_santa_hat(toilet_looks: Node3D, is_solid: bool = false) -> MeshInstance3D:
	var cloth: ShaderMaterial = paint("toy", {&"roughness": 0.6})
	var hat: MeshInstance3D = (
		show_solid(toilet_looks, santa_hat(), cloth) if is_solid else show(toilet_looks, santa_hat(), cloth))
	hat.transform = Transform3D(Basis.from_euler(Vector3(0.05, 0.4, 0.2)), _HAT_AT)
	return hat


## A round toy flying saucer. Its belly points down, and its beam comes out of there.
static func pod() -> Mesh:
	return Looks.mesh("heroes/pod", func() -> Mesh:
		var toy := ToyMesh.new()
		toy.painted(Color("6b4fe0")).at(Vector3.ZERO).turned(PackedVector2Array([
			Vector2(0.2, -0.25), Vector2(0.3, -0.25), Vector2(0.42, -0.15), Vector2(0.56, -0.07), Vector2(0.56, 0.0)]))
		toy.painted(Color("e4ddfa")).turned(PackedVector2Array([
			Vector2(0.56, -0.02), Vector2(0.56, 0.06), Vector2(0.45, 0.13), Vector2(0.34, 0.19)]))
		toy.painted(Color("6b4fe0")).at(Vector3(0, 0.175, 0)).ring(0.345, 0.035, 40, 10)
		toy.painted(Color("ffc93d"), 0.1).at(Vector3(0, 0.0, 0)).ring(0.555, 0.045)
		toy.at(Vector3(0, 0.195, 0)).ring(0.285, 0.035, 36, 10)
		toy.painted(Color("ffc93d"), 0.1).at(Vector3(0, -0.24, 0)).ring(0.215, 0.05, 32, 10)
		toy.painted(Color("fff0b8"), 1.0).at(Vector3(0, -0.24, 0), Vector3.ZERO, Vector3(1, 0.4, 1)).ball(0.2, 20)
		for i: int in 10:
			var turn: float = i * TAU / 10.0
			toy.painted(Color("ffb84a"), 1.0).tagged(Vector2(i / 10.0, 1.0))
			toy.at(Vector3(cos(turn) * 0.45, 0.135, sin(turn) * 0.45)).ball(0.05, 12)
		toy.tagged(Vector2.ZERO)
		_add_pilot(toy)
		toy.painted(Color("e4ddfa")).at(Vector3(0, 0.5, 0)).turned(PackedVector2Array([
			Vector2(0.05, -0.03), Vector2(0.02, 0.02), Vector2(0.013, 0.2), Vector2(0, 0.2)]), 1, 12)
		toy.painted(Color("ff4d5e"), 0.8).at(Vector3(0, 0.71, 0)).ball(0.05, 12)
		return toy.finish())


static func dome() -> Mesh:
	return Looks.mesh("heroes/dome", func() -> Mesh:
		return ToyMesh.new().at(Vector3(0, 0.2, 0)).turned(PackedVector2Array([
			Vector2(0.28, 0), Vector2(0.29, 0.16), Vector2(0.24, 0.27), Vector2(0.12, 0.33), Vector2(0, 0.33)])).finish())


## The pod's front seat is taken by a roll of toilet paper.
static func _add_pilot(toy: ToyMesh) -> void:
	toy.painted(Color("fffdf6"), 0.05).at(Vector3(0, 0.2, 0)).turned(PackedVector2Array([
		Vector2(0.05, 0.0), Vector2(0.14, 0.0), Vector2(0.145, 0.19), Vector2(0.05, 0.19), Vector2(0.05, 0.12)]), 1, 24)
	toy.painted(Color("2a2140")).at(Vector3(0, 0.2, 0)).turned(PackedVector2Array([Vector2(0.052, 0.17), Vector2(0, 0.17)]), 0, 16)
	for side: float in [-1.0, 1.0]:
		toy.painted(Color("2a2140")).at(Vector3(side * 0.05, 0.31, 0.135)).ball(0.022, 10)


static func _make_toilet() -> Mesh:
	var toy := ToyMesh.new()
	toy.at(Vector3(0, 0, 0.08)).turned(PackedVector2Array([
		Vector2(0, -0.5), Vector2(0.29, -0.5), Vector2(0.29, -0.4), Vector2(0.19, -0.3), Vector2(0.2, -0.18),
		Vector2(0.37, -0.06), Vector2(0.39, 0.1), Vector2(0.3, 0.12), Vector2(0.24, 0.06), Vector2(0.14, -0.08), Vector2(0, -0.1)]))
	toy.at(Vector3(0, 0.13, 0.09), Vector3.ZERO, Vector3(1, 0.8, 1.06)).ring(0.31, 0.09)
	toy.at(Vector3(0, 0.17, -0.36)).box(Vector3(0.7, 0.54, 0.26), 0.09)
	toy.at(Vector3(0, 0.47, -0.36)).box(Vector3(0.78, 0.12, 0.34), 0.055)
	toy.at(Vector3(0, 0.54, -0.36)).turned(PackedVector2Array([
		Vector2(0.08, -0.02), Vector2(0.08, 0.02), Vector2(0, 0.025)]), 1, 20)
	return toy.finish()
