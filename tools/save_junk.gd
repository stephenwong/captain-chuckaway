extends SceneTree
## Turns what make_junk.py measured out into Godot meshes. That script runs this one.

const _FOLDER: String = "res://game/junk/models/"


func _init() -> void:
	var source: String = OS.get_cmdline_user_args()[0]
	for file: String in DirAccess.get_files_at(source):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source.path_join(file)))
		var path: String = _FOLDER + file.get_basename() + ".res"
		var problem: Error = ResourceSaver.save(_mesh(data), path, ResourceSaver.FLAG_COMPRESS)
		assert(problem == OK, "Could not save " + path)
	quit()


func _mesh(data: Dictionary) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _triples(data.points)
	arrays[Mesh.ARRAY_NORMAL] = _triples(data.normals)
	var colours := PackedColorArray()
	for i: int in range(0, data.colours.size(), 4):
		colours.append(Color(data.colours[i], data.colours[i + 1], data.colours[i + 2], data.colours[i + 3]))
	arrays[Mesh.ARRAY_COLOR] = colours
	var looks := PackedVector2Array()
	for i: int in range(0, data.looks.size(), 2):
		looks.append(Vector2(data.looks[i], data.looks[i + 1]))
	arrays[Mesh.ARRAY_TEX_UV] = looks
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(data.faces)
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, load("res://game/junk/look/toy.tres"))
	# Simpler copies, which the game picks by itself for pieces that are small on the screen.
	mesh.generate_lods(25.0, 60.0, [])
	return mesh.get_mesh()


func _triples(numbers: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i: int in range(0, numbers.size(), 3):
		points.append(Vector3(numbers[i], numbers[i + 1], numbers[i + 2]))
	return points
