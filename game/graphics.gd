class_name Graphics
extends RefCounted
## How much work the phone does to draw the game. High is the full look, and only the player ever
## lowers it. Nothing here may change how a pile behaves.

enum Level { LOW, MEDIUM, HIGH }

## Scale is the size of the 3D picture compared with the screen. Words and buttons are always drawn
## at full size. Ripples are the black holes and waves that bend the picture, and sparks is the
## share of the flying bits in each blast.
const LOOKS: Dictionary[Level, Dictionary] = {
	Level.LOW: {
		"scale": 0.7, "smoothing": Viewport.MSAA_DISABLED, "glow": false, "ripples": false, "sparks": 0.5,
		"shadow_size": 1024, "shadow_edges": RenderingServer.SHADOW_QUALITY_HARD,
	},
	Level.MEDIUM: {
		"scale": 0.85, "smoothing": Viewport.MSAA_2X, "glow": true, "ripples": false, "sparks": 0.75,
		"shadow_size": 2048, "shadow_edges": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	},
	Level.HIGH: {
		"scale": 1.0, "smoothing": Viewport.MSAA_4X, "glow": true, "ripples": true, "sparks": 1.0,
		"shadow_size": 4096, "shadow_edges": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	},
}

## The level that the shadows were last set for, or -1 before the first time.
static var _shadows_for: int = -1


## Everything about the level that the player has chosen.
static func look() -> Dictionary:
	return LOOKS[Settings.graphics]


## A saved value that makes no sense counts as High.
static func readable(saved: Variant) -> Level:
	return saved as Level if saved is int and LOOKS.has(saved) else Level.HIGH


## Shows the chosen level on the whole screen and in every small 3D view, wherever it is.
static func apply(tree: SceneTree) -> void:
	var chosen: Dictionary = look()
	_apply_shadows(chosen)
	var views: Array[Node] = tree.root.find_children("*", "Viewport", true, false)
	views.append(tree.root)
	for view: Viewport in views:
		view.scaling_3d_scale = chosen.scale
		view.msaa_3d = chosen.smoothing
		# Every place with its own air has glow in the full look.
		var air: Environment = view.find_world_3d().environment
		if air != null:
			air.glow_enabled = chosen.glow
		var small := view as SubViewport
		if small != null and small.render_target_update_mode == SubViewport.UPDATE_ONCE:
			# This takes its picture again.
			small.render_target_update_mode = SubViewport.UPDATE_ONCE


## Only when the level has changed, because this makes the engine prepare every paint on the screen
## again. The first time counts too, since phones start with small hard shadows.
static func _apply_shadows(chosen: Dictionary) -> void:
	if _shadows_for == Settings.graphics:
		return
	_shadows_for = Settings.graphics
	RenderingServer.directional_shadow_atlas_set_size(chosen.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(chosen.shadow_edges)
