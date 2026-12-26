extends GutTest
## The crew's speech bubbles and chats: who is shown, how a chat goes on, and how it ends.

const _LONG: String = "It is you, Captain. You threw away the cores. I drew that too, on the back of the last form."

var _chat: Dictionary = {
	"id": &"dump_1", "who": &"pip", "lines": [
		{"who": &"pip", "mood": &"tired", "words": "First core home."},
		{"who": &"clause", "mood": &"blank", "words": "Describe the thief, Captain."},
		{"who": &"captain", "mood": &"smug", "words": "Tall. Dashing."},
	],
}


func _make_talk() -> CaptainTalk:
	var talk := CaptainTalk.new()
	talk.theme = preload("res://game/ui/theme/theme.tres")
	talk.size = Vector2(980, 400)
	add_child_autofree(talk)
	return talk


## A phone screen with a chat box above where the big button goes.
func _make_box(size: Vector2i = Vector2i(1080, 1920)) -> ChatBox:
	var phone := SubViewport.new()
	phone.size = size
	add_child_autofree(phone)
	var box := ChatBox.new()
	box.position = Vector2(44, size.y - 560.0 - ChatBox.HEIGHT)
	box.size = Vector2(size.x - 88.0, ChatBox.HEIGHT)
	phone.add_child(box)
	watch_signals(box)
	return box


func _tap(box: ChatBox, at: Vector2 = Vector2(500, 300)) -> void:
	for is_down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = is_down
		touch.position = at
		box.get_viewport().push_input(touch)


func test_the_captain_still_talks_when_nobody_is_named() -> void:
	var talk: CaptainTalk = _make_talk()
	talk.say("I meant to do that.", &"sheepish", 0.0)
	assert_eq(talk.who, &"captain")
	assert_true(talk.has_face())
	assert_false(talk._name.visible)
	talk.set_talk("Nearly had a sip there.", &"tired", &"pip")
	assert_eq(talk.who, &"pip")
	talk.set_talk("What button?", &"sheepish")
	assert_eq(talk.who, &"captain", "it goes back to the captain")


func test_a_missing_portrait_shows_the_name_instead() -> void:
	var talk: CaptainTalk = _make_talk()
	talk.set_talk("Tea's cold.", &"no_such_mood", &"pip")
	await wait_process_frames(2)
	assert_false(talk.has_face())
	assert_false(talk._face.visible)
	assert_true(talk._name.visible)
	assert_eq(talk._name.text, "Pip")
	assert_almost_eq(talk._bubble.position.x, 0.0, 0.1, "the bubble takes the empty place")
	assert_true(Rect2(Vector2.ZERO, talk.size).encloses(Rect2(talk._bubble.position, talk._bubble.size)))
	talk.set_talk("Splendid!", &"proud")
	assert_true(talk._face.visible, "a face comes back for the next speaker")
	assert_gt(talk._bubble.position.x, 100.0)
	talk.set_talk("Hello.", &"proud", &"stranger")
	assert_eq(talk._name.text, "Stranger", "even someone new gets a name")


func test_every_portrait_that_exists_can_be_found() -> void:
	assert_eq(CaptainTalk.faces_of(&"captain").size(), 3)
	for who: StringName in [&"pip", &"clause"]:
		for mood: StringName in CaptainTalk.MOODS[who]:
			var is_made: bool = ResourceLoader.exists("res://game/ui/%s/%s.webp" % [who, mood])
			assert_eq(CaptainTalk.find_face(who, mood) != null, is_made, "%s %s" % [who, mood])


func test_a_chat_shows_each_line_then_closes() -> void:
	var box: ChatBox = _make_box()
	assert_false(box.is_open())
	assert_false(box.visible)
	box.open(_chat)
	assert_true(box.is_open())
	assert_true(box.visible)
	assert_signal_emitted_with_parameters(box, "line_shown", [&"pip"])
	assert_eq(box._talk.words, "First core home.")
	box.next()
	assert_signal_emitted_with_parameters(box, "line_shown", [&"clause"])
	box.next()
	assert_signal_emitted_with_parameters(box, "line_shown", [&"captain"])
	assert_eq(box._talk.mood, &"smug")
	assert_signal_not_emitted(box, "closed")
	box.next()
	assert_false(box.is_open())
	assert_signal_emit_count(box, "line_shown", 3)
	assert_signal_emit_count(box, "closed", 1)
	box.next()
	box.close()
	assert_signal_emit_count(box, "closed", 1, "a closed chat stays closed")
	await wait_seconds(0.4)
	assert_false(box.visible)


func test_the_button_closes_a_chat_at_any_line() -> void:
	var box: ChatBox = _make_box()
	box.open(_chat)
	assert_eq(box._skip.text, "Skip")
	assert_true(box._more.visible)
	box._skip.pressed.emit()
	assert_false(box.is_open())
	assert_signal_emit_count(box, "closed", 1)
	assert_signal_emit_count(box, "line_shown", 1)


func test_a_single_line_has_nothing_to_skip() -> void:
	var box: ChatBox = _make_box()
	box.say(_chat.lines[1])
	assert_signal_emitted_with_parameters(box, "line_shown", [&"clause"])
	assert_eq(box._skip.text, "Close")
	assert_false(box._more.visible)
	assert_false(box._dots.visible)
	box.next()
	assert_signal_emit_count(box, "closed", 1)


func test_a_heading_says_which_dump_a_chat_is_about() -> void:
	var box: ChatBox = _make_box()
	box.open(_chat)
	assert_false(box._heading.visible)
	var headed: Dictionary = _chat.duplicate()
	headed.heading = "Back from Gravity Always Wins"
	headed.lines = [{"who": &"captain", "mood": &"proud", "words": _LONG}]
	box.open(headed)
	await wait_seconds(1.2)
	assert_true(box._heading.visible)
	assert_eq(box._heading.text, headed.heading)
	var place: Rect2 = box._heading.get_global_rect()
	assert_true(Rect2(0, 0, 1080, 1920).encloses(place))
	assert_false(place.intersects(box._talk._bubble.get_global_rect()), "even above the longest line")
	box.say(_chat.lines[0])
	assert_false(box._heading.visible, "a line by the way has none")


func test_nothing_to_say_opens_nothing() -> void:
	var box: ChatBox = _make_box()
	box.open({})
	box.say({})
	box.open({"id": &"empty", "lines": []})
	assert_false(box.is_open())
	assert_signal_not_emitted(box, "line_shown")
	assert_signal_not_emitted(box, "closed")


func test_a_tap_anywhere_shows_the_next_line() -> void:
	var box: ChatBox = _make_box()
	box.open(_chat)
	_tap(box)
	assert_signal_emit_count(box, "line_shown", 1, "a double tap does not run past the first line")
	await wait_seconds(0.4)
	_tap(box)
	assert_signal_emit_count(box, "line_shown", 2)
	await wait_seconds(0.4)
	_tap(box, box._talk.global_position + box._talk.size / 2.0)
	assert_signal_emit_count(box, "line_shown", 3, "the bubble lets a tap through")


func test_a_tap_on_a_button_is_not_a_tap_on_the_chat() -> void:
	var box: ChatBox = _make_box()
	var button := Button.new()
	button.position = Vector2(100, 1500)
	button.size = Vector2(880, 200)
	box.get_viewport().add_child(button)
	box.open(_chat)
	await wait_seconds(0.4)
	_tap(box, button.position + button.size / 2.0)
	assert_signal_emit_count(box, "line_shown", 1)
	assert_true(box.is_open())


func test_a_closed_chat_leaves_taps_alone() -> void:
	var box: ChatBox = _make_box()
	_tap(box)
	assert_false(box.get_viewport().is_input_handled())


func test_opening_again_while_a_chat_flies_off_keeps_it_open() -> void:
	var box: ChatBox = _make_box()
	box.open(_chat)
	box.close()
	box.open(_chat)
	await wait_seconds(0.5)
	assert_true(box.is_open())
	assert_true(box.visible)
	assert_almost_eq(box.modulate.a, 1.0, 0.01)


func test_the_longest_line_fits_with_and_without_a_portrait() -> void:
	var box: ChatBox = _make_box()
	for mood: StringName in [&"proud", &"no_such_mood"]:
		box.say({"who": &"captain", "mood": mood, "words": _LONG})
		await wait_seconds(1.2)
		var bubble: Rect2 = box._talk._bubble.get_global_rect()
		assert_true(box.get_global_rect().encloses(bubble), "%s: %s" % [mood, bubble])
		assert_lte(bubble.end.y, box._bar.get_global_rect().position.y, "it stays clear of the bar")
		assert_true(box.get_global_rect().encloses(box._skip.get_global_rect()))
