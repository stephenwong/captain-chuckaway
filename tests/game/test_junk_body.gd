extends GutTest
## Checks how one piece of junk shows its state.


func _piece() -> JunkBody:
	var body: JunkBody = JunkBody.create(load("res://game/junk/sofa.tres"))
	body.freeze = true
	add_child_autofree(body)
	return body


func test_only_a_chosen_piece_has_an_outline() -> void:
	var body: JunkBody = _piece()
	body.show_look(JunkBody.Look.READY)
	assert_null(body._outline)
	body.show_look(JunkBody.Look.CHOSEN)
	assert_true(body._outline.visible)
	body.show_look(JunkBody.Look.READY)
	assert_false(body._outline.visible)


func test_only_a_piece_that_can_be_tapped_has_the_glowing_line() -> void:
	var body: JunkBody = _piece()
	body.show_look(JunkBody.Look.DULL)
	assert_null(body._skin.material_override)
	body.show_look(JunkBody.Look.READY)
	assert_not_null(body._skin.material_override.next_pass, "the line")
	body.is_gone = true
	body.show_look(JunkBody.Look.READY)
	assert_null(body._skin.material_override, "no line on the way out")


func test_each_kind_has_its_own_line_so_two_groups_never_share_one() -> void:
	var codes: Dictionary[String, bool] = {}
	for type: JunkType in JunkType.load_all():
		codes[JunkBody._ready_paint(type).shader.code] = true
	assert_eq(codes.size(), JunkType.load_all().size())


func test_a_change_of_look_fades_in() -> void:
	var body: JunkBody = _piece()
	var skin: MeshInstance3D = body.model.get_child(0)
	assert_eq(skin.get_instance_shader_parameter(&"dull"), 0.0, "new pieces fall in bright")
	body.show_look(JunkBody.Look.DULL)
	await wait_seconds(0.3)
	assert_almost_eq(float(skin.get_instance_shader_parameter(&"dull")), 1.0, 0.001)


func test_a_hard_landing_squashes_the_looks_and_springs_back() -> void:
	var body: JunkBody = _piece()
	var skin: MeshInstance3D = body.model.get_child(0)
	body._bump_jelly(Vector3.DOWN * 8.0)
	await wait_physics_frames(3)
	assert_lt(skin.basis.y.length(), 0.95)
	assert_gt(skin.basis.x.length(), 1.0)
	await wait_seconds(1.5)
	assert_eq(skin.basis, Basis.IDENTITY)


func test_a_piece_that_is_sucked_in_ends_up_gone() -> void:
	var body: JunkBody = JunkBody.create(load("res://game/junk/crate.tres"))
	add_child(body)
	body.suck_into(Vector3(0, 1, 0), 0.1)
	assert_true(body.is_gone)
	await wait_seconds(0.3)
	assert_false(is_instance_valid(body))
