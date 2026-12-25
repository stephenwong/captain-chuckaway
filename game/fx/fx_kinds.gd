class_name FxKinds
extends RefCounted
## What flies out of each kind of junk, beside chips of its own colour.

const ALL: Array[String] = ["crate", "toilet", "sofa", "helmet", "rocket"]
const _DROPS: Dictionary = {
	"speed": 8.0, "gravity": 15.0, "drag": 1.0, "along": 1.0, "lift": 0.9, "size": 1.3, "glow": 0.25,
	"roughness": 0.08, "life": 1.0,
	"shade_a": Color("1f6dff"), "shade_b": Color("4f97ff"), "shade_c": Color("93c2ff"),
}
const _EXTRAS: Dictionary[String, Array] = {
	"crate": [[&"plank", {
		"speed": 8.0, "gravity": 13.0, "drag": 1.3, "spin": 13.0, "lift": 0.6, "size": 1.35, "glow": 0.22,
		"roughness": 0.5, "life": 1.15,
		"shade_a": Color("ff9a1f"), "shade_b": Color("c9640f"), "shade_c": Color("ffc169"),
	}]],
	"toilet": [[&"drop", _DROPS]],
	"sofa": [[&"feather", {
		"speed": 9.0, "gravity": 7.0, "drag": 4.2, "sway": 0.35, "spin": 3.0, "lift": 0.5, "size": 1.35,
		"glow": 0.16, "roughness": 0.9, "life": 1.35,
		"shade_a": Color("f6ecd6"), "shade_b": Color("a9e0bf"), "shade_c": Color("e9f2ee"),
	}], [&"spring", {
		"speed": 7.5, "gravity": 14.0, "drag": 1.0, "spin": 11.0, "lift": 0.9, "size": 1.35, "glow": 0.25,
		"roughness": 0.2, "life": 1.15,
		"shade_a": Color("c9d3ea"), "shade_b": Color("8f9cc0"), "shade_c": Color("e8eeff"),
	}]],
	"helmet": [[&"shard", {
		"speed": 9.5, "gravity": 13.0, "drag": 1.4, "spin": 14.0, "lift": 0.45, "size": 1.4, "glow": 0.3,
		"roughness": 0.04, "life": 1.05,
		"shade_a": Color("cfe0ff"), "shade_b": Color("86aaff"), "shade_c": Color("ffffff"),
	}]],
	"rocket": [[&"star", {
		"speed": 8.5, "gravity": 9.0, "drag": 1.6, "spin": 8.0, "lift": 0.6, "size": 1.15, "glow": 0.6,
		"roughness": 0.4, "life": 1.05,
		"shade_a": Color("ff5a36"), "shade_b": Color("ffb03a"), "shade_c": Color("fff0d0"),
	}]],
}


## Pairs of a shape and its settings. Unknown junk throws nothing extra.
static func extras(kind: String) -> Array:
	return _EXTRAS.get(kind, [])


## Rockets go up in flames. Everything else only smokes.
static func is_fiery(kind: String) -> bool:
	return kind == "rocket"
