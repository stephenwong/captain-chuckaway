class_name WorldParts
extends RefCounted
## The paints and shapes of this folder, made once and shared by way of Looks.


static func paint(shader: String, order: int = 0) -> ShaderMaterial:
	return Looks.paint("res://game/world/%s.gdshader" % shader, order)


static func mesh(name: String, build: Callable) -> Mesh:
	return Looks.mesh("world/" + name, build)
