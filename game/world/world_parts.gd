class_name WorldParts
extends RefCounted
## Keeps shaders and home-made shapes once they are ready, so the next scene opens without a pause.

static var _shaders: Dictionary[String, Shader] = {}
static var _meshes: Dictionary[String, Mesh] = {}


## A new material that uses one of the shaders in this folder.
static func paint(shader: String, priority: int = 0) -> ShaderMaterial:
	if not _shaders.has(shader):
		_shaders[shader] = load("res://game/world/%s.gdshader" % shader)
	var material := ShaderMaterial.new()
	material.shader = _shaders[shader]
	material.render_priority = priority
	return material


## The shape with this name. Build is only called the first time.
static func mesh(name: String, build: Callable) -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = build.call()
	return _meshes[name]
