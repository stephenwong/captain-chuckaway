class_name JunkType
extends Resource
## Everything that defines one kind of junk. Add a .tres file here to add a kind.

const FOLDER: String = "res://game/junk/"

@export var name: String
@export var mass: float = 1.0
@export var colour: Color
## What it bumps with.
@export var parts: Array[JunkPart]
## What it looks like. Made by tools/make_junk.py to fit the parts closely.
@export var model: Mesh


## The name that sounds, effects and pictures know it by.
func kind() -> String:
	return name.to_lower()


## Every kind, always in the same order.
static func load_all() -> Array[JunkType]:
	var files: PackedStringArray = ResourceLoader.list_directory(FOLDER)
	files.sort()
	var types: Array[JunkType] = []
	for file: String in files:
		if file.ends_with(".tres"):
			types.append(load(FOLDER + file))
	return types
