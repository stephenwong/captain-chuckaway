class_name Looks
extends RefCounted
## Paints, shapes and models that every part of the game makes in the same way. Shaders and shapes are kept
## once they are ready, because making one again in the middle of play is a stutter.

static var _shaders: Dictionary[String, Shader] = {}
static var _meshes: Dictionary[String, Mesh] = {}
static var _disc: GradientTexture2D


## A new paint that uses the shader at this path. Order decides which of two see-through things is drawn last.
static func paint(path: String, order: int = 0) -> ShaderMaterial:
	if not _shaders.has(path):
		_shaders[path] = load(path)
	var fresh := ShaderMaterial.new()
	fresh.shader = _shaders[path]
	fresh.render_priority = order
	return fresh


## The shape with this name. Build is only called the first time. Names start with the folder that owns them.
static func mesh(name: String, build: Callable) -> Mesh:
	if not _meshes.has(name):
		_meshes[name] = build.call()
	return _meshes[name]


## Adds something that throws no shadow, unless asked to.
static func show(parent: Node3D, shape: Mesh, look: Material, has_shadow: bool = false) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.material_override = look
	if not has_shadow:
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)
	return model


## An unlit colour. Set through to draw it in front of everything, so buried things still show.
static func glow(colour: Color, through: bool = false) -> StandardMaterial3D:
	var fresh := StandardMaterial3D.new()
	fresh.albedo_color = colour
	fresh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fresh.no_depth_test = through
	fresh.render_priority = 1 if through else 0
	if colour.a < 1.0:
		fresh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return fresh


## A round spot of light that fades to nothing at its edge.
static func soft_glow(colour: Color, order: int = 0) -> StandardMaterial3D:
	var fresh: StandardMaterial3D = glow(colour)
	fresh.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fresh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fresh.albedo_texture = _soft_disc()
	fresh.render_priority = order
	return fresh


static func _soft_disc() -> Texture2D:
	if _disc != null:
		return _disc
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.25, 0.55, 1.0] as PackedFloat32Array
	fade.colors = [Color.WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)] as PackedColorArray
	_disc = GradientTexture2D.new()
	_disc.gradient = fade
	_disc.fill = GradientTexture2D.FILL_RADIAL
	_disc.fill_from = Vector2(0.5, 0.5)
	_disc.fill_to = Vector2(0.5, 0.0)
	_disc.width = 128
	_disc.height = 128
	return _disc
