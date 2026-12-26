extends GutTest
## The crew on the ship: their stand-ins, how their moves are layered, and their lights.
## Everything here passes with no models and no new portraits, and checks each one once it exists.

const _MOODS: Dictionary[StringName, Array] = {
	&"captain": [&"proud", &"smug", &"sheepish"],
	&"pip": [&"tired", &"amused", &"alarmed"],
	&"clause": [&"blank", &"suspicious", &"delighted"],
}
const _MOST_TRIANGLES: int = 25000
const _REPEATING: Array[StringName] = [&"idle", &"look"]


func _add(crew: CrewMember) -> CrewMember:
	add_child_autofree(crew)
	# The tests decide when time passes and when anyone blinks.
	crew.set_process(false)
	for tree: AnimationTree in crew.find_children("*", "AnimationTree", true, false):
		tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return crew


func _pass_time(crew: CrewMember, seconds: float) -> void:
	var tree: AnimationTree = crew.find_children("*", "AnimationTree", true, false)[0]
	for i: int in roundi(seconds / 0.05):
		tree.advance(0.05)


## A tiny model with one bone for each kind of move, set up as Godot loads a real one.
func _tiny_model(moves: Array[StringName]) -> Node3D:
	var model := Node3D.new()
	var bones := Skeleton3D.new()
	bones.name = "Skeleton3D"
	model.add_child(bones)
	for bone: String in ["chest", "head", "lid", "arm"]:
		bones.add_bone(bone)
	var library := AnimationLibrary.new()
	for move: StringName in moves:
		match move:
			&"idle": library.add_animation(move, _turning(["chest"], 2.0, true))
			&"look": library.add_animation(move, _turning(["head"], 3.0, true))
			&"blink": library.add_animation(move, _turning(["lid"], 0.4, false))
			_: library.add_animation(move, _turning(["chest", "head", "lid", "arm"], 1.0, false))
	var player := AnimationPlayer.new()
	player.add_animation_library(&"", library)
	model.add_child(player)
	return model


## Turns some bones by half a radian and back.
func _turning(bones: Array[String], length: float, is_repeating: bool) -> Animation:
	var move := Animation.new()
	move.length = length
	move.loop_mode = Animation.LOOP_LINEAR if is_repeating else Animation.LOOP_NONE
	for bone: String in bones:
		var track: int = move.add_track(Animation.TYPE_ROTATION_3D)
		move.track_set_path(track, NodePath("Skeleton3D:" + bone))
		move.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
		move.rotation_track_insert_key(track, length / 2.0, Quaternion(Vector3.RIGHT, 0.5))
		move.rotation_track_insert_key(track, length, Quaternion.IDENTITY)
	return move


func _tiny_crew(moves: Array[StringName] = CrewMember.MOVES) -> CrewMember:
	return _add(CrewMember.with_body(_tiny_model(moves), true))


func _turn_of(crew: CrewMember, bone: String) -> float:
	var bones: Skeleton3D = crew.find_children("*", "Skeleton3D", true, false)[0]
	return bones.get_bone_pose_rotation(bones.find_bone(bone)).get_angle()


## The space a body takes up, in the crew member's own metres.
func _box_of(body: Node3D) -> AABB:
	var box := AABB()
	for model: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var here: AABB = body.global_transform.affine_inverse() * model.global_transform * model.get_aabb()
		box = box.merge(here) if box.has_volume() else here
	return box


func test_everyone_can_be_made_whatever_files_exist() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		var crew: CrewMember = _add(CrewMember.create(who))
		var file: String = "res://game/crew/%s.glb" % who
		assert_eq(crew.has_model(), ResourceLoader.exists(file), who)
		assert_gt(crew.find_children("*", "MeshInstance3D", true, false).size(), 0, who)
		for move: StringName in CrewMember.MOVES:
			crew.play(move)
		_pass_time(crew, 0.2)
		assert_almost_eq(_box_of(crew).position.y, 0.0, 0.06, "%s stands on the floor" % who)


func test_a_file_that_cannot_be_loaded_leaves_a_stand_in() -> void:
	var model := PackedScene.new()
	var body: Node3D = _tiny_model([&"idle"])
	for part: Node in body.find_children("*", "", true, false):
		part.owner = body
	model.pack(body)
	body.free()
	assert_true(_add(CrewMember.made_from(&"pip", model, null)).has_model())
	# A damaged file loads as nothing.
	var portrait: CrewMember = _add(CrewMember.made_from(&"pip", null, PlaceholderTexture2D.new()))
	assert_false(portrait.has_model())
	assert_true((portrait.find_child("Body", true, false) as MeshInstance3D).mesh is QuadMesh, "a card")
	var shape: CrewMember = _add(CrewMember.made_from(&"pip", null, null))
	assert_false(shape.has_model())
	assert_true((shape.find_child("Body", true, false) as MeshInstance3D).mesh is ArrayMesh, "a figure")


func test_stand_ins_have_the_right_height() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		for body: Node3D in [CrewMember.figure(who), CrewMember.card(who, PlaceholderTexture2D.new())]:
			var crew: CrewMember = _add(CrewMember.with_body(body, false))
			assert_false(crew.has_model())
			var box: AABB = _box_of(crew)
			assert_almost_eq(box.position.y, 0.0, 0.01, who)
			assert_almost_eq(box.end.y, CrewMember.HEIGHTS[who], 0.01, who)


func test_stand_ins_breathe_and_react_with_their_feet_still() -> void:
	var crew: CrewMember = _add(CrewMember.with_body(CrewMember.figure(&"pip"), false))
	_pass_time(crew, 0.1)
	var before: float = _box_of(crew).end.y
	_pass_time(crew, 1.0)
	assert_ne(_box_of(crew).end.y, before, "breathing")
	crew.play(&"tapped")
	_pass_time(crew, 0.2)
	assert_true(crew.is_playing(&"tapped"))
	assert_almost_eq(_box_of(crew).position.y, 0.0, 0.01)


func test_a_missing_move_does_nothing() -> void:
	var crew: CrewMember = _tiny_crew([&"idle"])
	for move: StringName in [&"look", &"habit", &"tapped", &"blink", &"dance"]:
		crew.play(move)
		_pass_time(crew, 0.1)
		assert_false(crew.is_playing(move), move)
	crew._process(60.0)
	assert_gt(_turn_of(crew, "chest"), 0.0, "still breathing")
	var still: CrewMember = _add(CrewMember.with_body(Node3D.new(), true))
	still.play(&"tapped")
	assert_false(still.is_playing(&"tapped"), "a model with no moves at all")


func test_a_model_without_breathing_can_still_react() -> void:
	var crew: CrewMember = _tiny_crew([&"tapped"])
	crew.play(&"tapped")
	_pass_time(crew, 0.5)
	assert_gt(_turn_of(crew, "arm"), 0.3)


func test_breathing_and_looking_around_repeat() -> void:
	var crew: CrewMember = _tiny_crew()
	# Both are halfway through a later round here, and each only moves its own bone.
	_pass_time(crew, 9.0)
	assert_almost_eq(_turn_of(crew, "chest"), 0.5, 0.1)
	_pass_time(crew, 1.5)
	assert_almost_eq(_turn_of(crew, "head"), 0.5, 0.1)
	assert_almost_eq(_turn_of(crew, "arm"), 0.0, 0.001)


func test_breathing_carries_on_during_a_blink_and_a_look() -> void:
	var calm: CrewMember = _tiny_crew()
	var busy: CrewMember = _tiny_crew()
	_pass_time(calm, 0.4)
	_pass_time(busy, 0.4)
	busy.play(&"look")
	busy.play(&"blink")
	for i: int in 10:
		_pass_time(calm, 0.05)
		_pass_time(busy, 0.05)
		assert_almost_eq(_turn_of(busy, "chest"), _turn_of(calm, "chest"), 0.001)
		if i == 4:
			assert_gt(_turn_of(busy, "lid"), 0.3, "the eyes close")
	assert_almost_eq(_turn_of(busy, "lid"), 0.0, 0.01, "and open again")
	assert_false(busy.is_playing(&"blink"))


func test_looking_starts_again_when_asked() -> void:
	var crew: CrewMember = _tiny_crew()
	_pass_time(crew, 1.0)
	crew.play(&"look")
	await wait_seconds(0.8)
	_pass_time(crew, 0.05)
	assert_lt(_turn_of(crew, "head"), 0.1)
	_pass_time(crew, 1.4)
	assert_almost_eq(_turn_of(crew, "head"), 0.5, 0.1)


func test_a_tap_plays_once_over_the_whole_body() -> void:
	var crew: CrewMember = _tiny_crew()
	crew.play(&"habit")
	_pass_time(crew, 0.3)
	assert_true(crew.is_playing(&"habit"))
	crew.play(&"tapped")
	_pass_time(crew, 0.5)
	assert_true(crew.is_playing(&"tapped"))
	assert_false(crew.is_playing(&"habit"), "the tap takes over")
	assert_gt(_turn_of(crew, "arm"), 0.3)
	_pass_time(crew, 1.5)
	assert_false(crew.is_playing(&"tapped"))
	assert_almost_eq(_turn_of(crew, "arm"), 0.0, 0.001)
	var before: float = _turn_of(crew, "chest")
	_pass_time(crew, 0.3)
	assert_ne(_turn_of(crew, "chest"), before, "breathing goes on")


func test_the_habit_comes_every_8_to_15_seconds() -> void:
	var crew: CrewMember = _tiny_crew()
	for round_number: int in 5:
		var waited: float = 0.0
		while not crew.is_playing(&"habit") and waited < 20.0:
			crew._process(0.25)
			_pass_time(crew, 0.05)
			waited += 0.25
		assert_between(waited, 8.0 - 0.25, 15.0 + 0.25)
		_pass_time(crew, 1.5)
		assert_false(crew.is_playing(&"habit"))


func test_finished_models_keep_to_the_plan() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		var crew: CrewMember = _add(CrewMember.create(who))
		if not crew.has_model():
			pass_test("%s has no model yet" % who)
			continue
		var player: AnimationPlayer = crew.find_children("*", "AnimationPlayer", true, false)[0]
		for move: StringName in CrewMember.MOVES:
			assert_true(player.has_animation(move), "%s: %s" % [who, move])
			if player.has_animation(move):
				var repeats: bool = player.get_animation(move).loop_mode != Animation.LOOP_NONE
				assert_eq(repeats, move in _REPEATING, "%s: %s repeats" % [who, move])
		var triangles: int = 0
		for model: MeshInstance3D in crew.find_children("*", "MeshInstance3D", true, false):
			for surface: int in model.mesh.get_surface_count():
				triangles += (model.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		assert_between(triangles, 1, _MOST_TRIANGLES, who)
		var box: AABB = _box_of(crew)
		assert_almost_eq(box.position.y, 0.0, 0.03, who)
		assert_almost_eq(box.end.y, CrewMember.HEIGHTS[who], 0.03, who)


func _model_of(who: StringName) -> CrewMember:
	var crew: CrewMember = _add(CrewMember.create(who))
	if crew.has_model():
		return crew
	pass_test("%s has no model yet" % who)
	return null


## The bones that a move really turns, slides or stretches. The import adds a track with one key for all the others.
func _moving(clip: Animation) -> Array[String]:
	var bones: Array[String] = []
	for track: int in clip.get_track_count():
		var bone := String(clip.track_get_path(track).get_concatenated_subnames())
		if clip.track_get_key_count(track) > 1 and not bones.has(bone):
			bones.append(bone)
	return bones


func test_each_move_of_a_finished_model_keeps_to_its_own_parts() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		var crew: CrewMember = _model_of(who)
		if crew == null:
			continue
		var player: AnimationPlayer = crew.find_children("*", "AnimationPlayer", true, false)[0]
		var breathing: Array[String] = _moving(player.get_animation(&"idle"))
		assert_gt(breathing.size(), 0, who)
		for bone: String in breathing:
			assert_false(bone.begins_with("lid") or bone.begins_with("eye") or bone == "head", "%s breathes with %s" % [who, bone])
		for bone: String in _moving(player.get_animation(&"look")):
			assert_true(bone.begins_with("eye") or bone == "head", "%s looks with %s" % [who, bone])
		for bone: String in _moving(player.get_animation(&"blink")):
			assert_true(bone.begins_with("eye" if who == &"clause" else "lid"), "%s blinks with %s" % [who, bone])
		assert_eq(_moving(player.get_animation(&"blink")).size(), 2, "%s has two eyes" % who)
		var blinking: Array[String] = _moving(player.get_animation(&"blink"))
		for bone: String in _moving(player.get_animation(&"look")):
			assert_does_not_have(blinking, bone, "%s: a blink would stop the look" % who)
		for move: StringName in CrewMember.MOVES:
			assert_false(_moving(player.get_animation(move)).has("root"), "%s: the feet stay still in %s" % [who, move])


func test_the_whole_body_moves_of_a_finished_model_start_and_end_as_it_stands() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		var crew: CrewMember = _model_of(who)
		if crew == null:
			continue
		var player: AnimationPlayer = crew.find_children("*", "AnimationPlayer", true, false)[0]
		var bones: Skeleton3D = crew.find_children("*", "Skeleton3D", true, false)[0]
		for move: StringName in CrewMember.MOVES:
			var clip: Animation = player.get_animation(move)
			for track: int in clip.get_track_count():
				var rest: Transform3D = bones.get_bone_rest(bones.find_bone(clip.track_get_path(track).get_concatenated_subnames()))
				for key: int in [0, clip.track_get_key_count(track) - 1]:
					var value: Variant = clip.track_get_key_value(track, key)
					var here: String = "%s: %s, %s, key %d" % [who, move, clip.track_get_path(track), key]
					match clip.track_get_type(track):
						Animation.TYPE_ROTATION_3D:
							assert_lt((value as Quaternion).angle_to(rest.basis.get_rotation_quaternion()), 0.02, here)
						Animation.TYPE_POSITION_3D:
							assert_lt((value as Vector3).distance_to(rest.origin), 0.004, here)
						Animation.TYPE_SCALE_3D:
							assert_lt((value as Vector3).distance_to(Vector3.ONE), 0.01, here)


func test_a_finished_model_closes_its_eyes_while_it_breathes() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		var crew: CrewMember = _model_of(who)
		var calm: CrewMember = _model_of(who)
		if crew == null:
			continue
		var bones: Skeleton3D = crew.find_children("*", "Skeleton3D", true, false)[0]
		var others: Skeleton3D = calm.find_children("*", "Skeleton3D", true, false)[0]
		var player: AnimationPlayer = crew.find_children("*", "AnimationPlayer", true, false)[0]
		var blinking: Array[String] = _moving(player.get_animation(&"blink"))
		_pass_time(crew, 0.5)
		_pass_time(calm, 0.5)
		crew.play(&"blink")
		# The first step only starts the move.
		_pass_time(crew, 0.15)
		_pass_time(calm, 0.15)
		for i: int in bones.get_bone_count():
			var bone: String = bones.get_bone_name(i)
			if bone.begins_with("lid"):
				assert_gt(rad_to_deg(bones.get_bone_pose_rotation(i).angle_to(bones.get_bone_rest(i).basis.get_rotation_quaternion())), 35.0, "%s: %s" % [who, bone])
			elif bone in blinking:
				# Clause's eyes are lights, which flatten instead.
				var size: Vector3 = bones.get_bone_pose_scale(i)
				assert_lt(minf(size.x, minf(size.y, size.z)), 0.3, "%s: %s" % [who, bone])
			else:
				assert_true(bones.get_bone_pose(i).is_equal_approx(others.get_bone_pose(i)), "%s: %s goes on as before" % [who, bone])


func test_finished_models_are_light_enough_to_draw() -> void:
	for who: StringName in CrewMember.HEIGHTS:
		var crew: CrewMember = _model_of(who)
		if crew == null:
			continue
		var surfaces: int = 0
		for model: MeshInstance3D in crew.find_children("*", "MeshInstance3D", true, false):
			surfaces += model.mesh.get_surface_count()
			for surface: int in model.mesh.get_surface_count():
				var paint: BaseMaterial3D = model.mesh.surface_get_material(surface)
				for kind: int in BaseMaterial3D.TEXTURE_MAX:
					var picture: Texture2D = paint.get_texture(kind as BaseMaterial3D.TextureParam)
					if picture == null:
						continue
					assert_true(picture.get_image().is_compressed(), "%s: %s is packed for phones" % [who, picture.resource_path])
					assert_true(picture.get_image().has_mipmaps(), "%s: %s has small copies" % [who, picture.resource_path])
					assert_between(picture.get_width(), 1, 2048, picture.resource_path)
		assert_between(surfaces, 1, 4, "%s: draw calls" % who)


func test_a_bone_that_a_move_leaves_alone_does_not_stop() -> void:
	# Godot's import gives each such bone a track with one key.
	var model: Node3D = _tiny_model(CrewMember.MOVES)
	var blink: Animation = (model.get_child(1) as AnimationPlayer).get_animation(&"blink")
	var track: int = blink.add_track(Animation.TYPE_ROTATION_3D)
	blink.track_set_path(track, ^"Skeleton3D:chest")
	blink.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
	var crew: CrewMember = _add(CrewMember.with_body(model, true))
	_pass_time(crew, 0.9)
	crew.play(&"blink")
	_pass_time(crew, 0.1)
	assert_gt(_turn_of(crew, "chest"), 0.4)


func test_portraits_are_drawn_and_kept_small_in_memory() -> void:
	for who: StringName in _MOODS:
		# The captain is also shown large, on the title.
		var size: int = 768 if who == &"captain" else 640
		for mood: StringName in _MOODS[who]:
			var face: Texture2D = CaptainTalk.find_face(who, mood)
			assert_eq(face.get_size(), Vector2(size, size), "%s %s" % [who, mood])
			assert_true(face.get_image().is_compressed(), "%s %s" % [who, mood])


func test_each_room_has_its_own_lamp_and_the_rim_light_stays_on() -> void:
	var lights := CrewLights.new()
	add_child_autofree(lights)
	var lamps: Array[Node] = lights.find_children("*", "OmniLight3D", true, false)
	var suns: Array[Node] = lights.find_children("*", "DirectionalLight3D", true, false)
	assert_eq(lamps.size(), 3)
	assert_eq(suns.size(), 2)
	assert_eq(suns.filter(func(sun: DirectionalLight3D) -> bool: return sun.shadow_enabled).size(), 1)
	assert_eq(_shining(lamps), 0, "every room starts dark")
	assert_eq(_shining(suns), 2, "but everyone can be seen")
	lights.set_room(&"pip", 1.0)
	assert_eq(_shining(lamps), 1)
	lights.set_room(&"captain", 0.5)
	assert_eq(_shining(lamps), 2)
	lights.set_room(&"pip", 0.0)
	assert_eq(_shining(lamps), 1)
	lights.set_room(&"nobody", 1.0)
	assert_eq(_shining(lamps), 1)
	assert_eq(_shining(suns), 2)


func test_the_sky_gives_metal_something_bright_to_reflect() -> void:
	assert_same(CrewLights.sky(), CrewLights.sky(), "it is only painted once")
	var in_front: Color = _sky_light(Vector3(-1.1, 0.9, 1.5))
	assert_gt(in_front.g, 1.0, "bright in front")
	assert_gt(in_front.r, in_front.b, "and warm")
	for side: float in [-1.0, 1.0]:
		var behind: Color = _sky_light(Vector3(side, 0.3, -1.3))
		assert_gt(behind.b, behind.r * 2.0, "cool behind")
	assert_lt(_sky_light(Vector3(1, 0, 1)).g, 0.2, "with dark in between")


## How much light comes from this side of the sky.
func _sky_light(from: Vector3) -> Color:
	var picture: Image = (CrewLights.sky().sky_material as PanoramaSkyMaterial).panorama.get_image()
	var way: Vector3 = from.normalized()
	# Godot puts the way to -Z at the left edge of the picture.
	var across: float = fposmod(atan2(way.x, -way.z) / TAU, 1.0)
	return picture.get_pixelv(Vector2i((Vector2(across, acos(way.y) / PI) * Vector2(picture.get_size())).floor()))


func _shining(lamps: Array[Node]) -> int:
	return lamps.filter(func(lamp: Light3D) -> bool: return lamp.light_energy > 0.0).size()
