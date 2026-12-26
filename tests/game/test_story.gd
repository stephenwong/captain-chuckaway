extends GutTest
## What each core switches on, who has something to say, and that the words match the script.

const _SCRIPT: String = "res://working-docs/crew-chats.md"
const _CREW: Array[StringName] = [&"captain", &"pip", &"clause"]
const _MOODS: Dictionary[StringName, Array] = {
	&"captain": [&"proud", &"smug", &"sheepish"],
	&"pip": [&"tired", &"amused", &"alarmed"],
	&"clause": [&"blank", &"suspicious", &"delighted"],
}
const _ROOMS: Array[StringName] = [&"bridge", &"engine", &"office", &"bathroom", &"lounge", &"hull"]
const _LONGEST: int = 90


func before_all() -> void:
	Settings.path = "user://test-story.cfg"


func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


func test_each_core_lights_one_place_in_order() -> void:
	var levels: Array[Array] = []
	for count: int in Dumps.ALL.size() + 1:
		levels.append(_ROOMS.map(func(room: StringName) -> int: return Story.room_level(room, count)))
	assert_eq(levels, [
		[0, 0, 0, 0, 0, 0],
		[1, 0, 0, 0, 0, 0],
		[1, 1, 0, 0, 0, 0],
		[1, 1, 1, 0, 0, 0],
		[1, 1, 1, 1, 0, 0],
		[1, 1, 1, 1, 1, 0],
		[2, 1, 1, 1, 1, 0],
		[2, 2, 1, 1, 1, 0],
		[2, 2, 2, 1, 1, 0],
		[2, 2, 2, 2, 1, 0],
		[2, 2, 2, 2, 2, 0],
		[2, 2, 2, 2, 2, 1],
		[2, 2, 2, 2, 2, 2],
	] as Array[Array])


func test_dumps_count_in_any_order_and_only_with_the_first_star() -> void:
	assert_eq(Story.beaten_count(), 0)
	_beat([9, 2, 11])
	assert_eq(Story.beaten_count(), 3)
	Settings.stars[4] = [false, true, false]
	assert_eq(Story.beaten_count(), 3, "the core is the first star")


func test_only_the_twelve_real_dumps_count() -> void:
	_beat([Dumps.SURPRISE, Dumps.ALL.size()], true)
	assert_eq(Story.beaten_count(), 0)
	assert_false(Story.has_toilet())


func test_the_toilet_is_home_once_any_dump_has_its_third_star() -> void:
	_beat([3])
	assert_false(Story.has_toilet())
	_beat([7], true)
	assert_true(Story.has_toilet())


func test_the_next_dump_is_the_first_one_not_beaten() -> void:
	assert_eq(Story.next_dump(), 0)
	_beat([0, 1, 5])
	assert_eq(Story.next_dump(), 2, "a dump beaten early does not move the story on")
	_beat([2, 3, 4])
	assert_eq(Story.next_dump(), 6)
	_beat(range(Dumps.ALL.size()))
	assert_eq(Story.next_dump(), Dumps.SURPRISE)


func test_dumps_open_one_at_a_time() -> void:
	for beaten: int in Dumps.ALL.size() + 1:
		_beat(range(beaten))
		var open: Array = range(Dumps.ALL.size()).filter(Story.is_open)
		assert_eq(open, range(mini(beaten + 1, Dumps.ALL.size())))
		assert_true(Story.is_open(Dumps.SURPRISE))


func test_a_dump_that_already_has_stars_stays_open() -> void:
	_beat([4, 9])
	assert_eq(range(Dumps.ALL.size()).filter(Story.is_open), [0, 4, 9])


func test_next_pile_never_leads_to_a_locked_dump() -> void:
	_beat([0, 1, 2, 7])
	assert_eq(Story.dump_after(0), 1, "a replay goes on to the one after it")
	assert_eq(Story.dump_after(2), 3)
	assert_eq(Story.dump_after(7), 3, "dump 9 is still locked")
	assert_eq(Story.dump_after(Dumps.SURPRISE), Dumps.SURPRISE)
	_beat(range(Dumps.ALL.size()))
	assert_eq(Story.dump_after(11), Dumps.SURPRISE)


func test_a_chat_waits_until_every_dump_before_it_is_beaten() -> void:
	_beat([0, 4, 5])
	assert_eq(Story.chapters(), 1)
	_beat([1, 2, 3])
	assert_eq(Story.chapters(), 6)


func test_each_chat_is_headed_by_its_own_dump_and_leads_to_the_next() -> void:
	var heard := PackedStringArray()
	for chapter: int in Dumps.ALL.size() + 1:
		var chat: Dictionary = _offers(12, heard)[0]
		assert_eq(chat.heading, "Back from " + Dumps.named(chapter - 1) if chapter > 0 else "")
		if chapter < Dumps.ALL.size():
			# On the first visit Pip has the last word, after the captain has named the dump.
			assert_string_contains(chat.lines[-1 if chapter > 0 else 2].words, Dumps.named(chapter))
		heard.append(chat.id)
	assert_eq(Story.toilet_chat(true, []).heading, "")


func test_each_core_has_news_from_clause() -> void:
	assert_eq(Story.news(0), {})
	assert_eq(Story.news(13), {})
	var told: Array[String] = []
	for count: int in range(1, Dumps.ALL.size() + 1):
		var line: Dictionary = Story.news(count)
		assert_eq(line.who, &"clause")
		assert_does_not_have(told, line.words)
		told.append(line.words)


func test_main_chats_come_one_at_a_time_from_first_to_last() -> void:
	var heard := PackedStringArray()
	var order: Array[String] = []
	for turn: int in Dumps.ALL.size() + 1:
		var offers: Array[Dictionary] = _offers(12, heard)
		assert_eq(offers.size(), 1, "only one person has something new to say")
		var chat: Dictionary = offers[0]
		assert_eq(chat.who, chat.lines[0].who, "it belongs to whoever speaks first")
		order.append(chat.id)
		heard.append(chat.id)
	assert_eq(order, [
		"first", "dump_1", "dump_2", "dump_3", "dump_4", "dump_5", "dump_6",
		"dump_7", "dump_8", "dump_9", "dump_10", "dump_11", "dump_12",
	] as Array[String])
	assert_eq(_offers(12, heard), [] as Array[Dictionary])


func test_a_chat_waits_for_its_core() -> void:
	assert_eq(_offers(0, ["first"]), [] as Array[Dictionary])
	assert_eq(_offers(1, ["first"])[0].id, "dump_1")
	assert_eq(_offers(1, ["first", "dump_1"]), [] as Array[Dictionary])


func test_unknown_chats_in_a_save_are_ignored() -> void:
	assert_eq(_offers(2, ["first", "nonsense", "dump_1"])[0].id, "dump_2")


func test_a_player_with_cores_is_welcomed_back_instead() -> void:
	var fresh: Dictionary = Story.chat_for(&"captain", 0, [])
	_beat([3])
	var back: Dictionary = Story.chat_for(&"captain", 0, [])
	assert_eq([fresh.id, back.id], ["first", "first"])
	assert_ne(fresh.lines, back.lines)


func test_the_toilet_chat_keeps_out_of_the_main_order() -> void:
	assert_eq(Story.toilet_chat(false, []), {})
	assert_eq(Story.toilet_chat(true, []).id, "toilet")
	assert_eq(Story.toilet_chat(true, ["toilet"]), {})
	assert_eq(_offers(12, ["toilet"])[0].id, "first")


func test_spare_lines_go_round_in_order_and_change_after_the_end() -> void:
	for who: StringName in _CREW:
		var size: int = Story._SPARE[who].size()
		assert_eq(Story.spare_line(who, 1, []), Story.as_line(Story._SPARE[who][1]))
		assert_eq(Story.spare_line(who, size, []), Story.spare_line(who, 0, []))
		assert_eq(Story.spare_line(who, 0, []).who, who)
		assert_eq(Story.spare_line(who, 0, ["dump_12"]), Story.as_line(Story._SPARE_AFTER_THE_END[who][0]))


func test_pip_speaks_for_the_empty_rooms_only() -> void:
	for room: StringName in [&"lounge", &"bathroom"]:
		assert_eq(Story.room_line(room, 0).who, &"pip")
		assert_ne(Story.room_line(room, 0), Story.room_line(room, 1))
		assert_eq(Story.room_line(room, 3), Story.room_line(room, 0))
	assert_eq(Story.room_line(&"bridge", 0), {})


func test_the_captain_introduces_every_dump_but_the_first_lesson() -> void:
	assert_eq(CrewLines.before(0, true), {}, "Pip is teaching")
	assert_string_contains(CrewLines.before(0, false).words, "wobbly step")
	assert_string_contains(CrewLines.before(11, false).words, "big clear-out")
	assert_string_contains(CrewLines.before(Dumps.SURPRISE, false).words, "surprise pile")


func test_pip_gives_the_hints() -> void:
	assert_eq(CrewLines.hint(&"hint_tap").who, &"pip")
	assert_eq(CrewLines.hint(&"hint_tap").words.split("\n").size(), 2, "it fits on two lines")


func test_results_use_the_first_set_that_fits() -> void:
	var lost := LevelRun.new(0)
	var won: LevelRun = _won(2)
	var last_tap: LevelRun = _won(0)
	var with_toilet: LevelRun = _won(0, true)
	assert_eq(_words(lost), _set_of("loss"))
	assert_eq(_words(lost, true), _set_of("loss"), "a lost core comes before a flushed toilet")
	assert_eq(_words(_won(2, true), false, false, 2), _set_of("perfect"))
	assert_eq(_words(won, true), _set_of("flushed"))
	assert_eq(_words(with_toilet), _set_of("saved"), "the toilet comes before the last tap")
	assert_eq(_words(last_tap), _set_of("narrow"))
	assert_eq(_words(last_tap, false, true), _set_of("win", 0), "staying for the toilet is not a narrow escape")
	assert_eq(_words(won), _set_of("win"))


func test_numbers_are_filled_in() -> void:
	assert_eq(_result(_won(2), 0).words, "Core recovered. Taps left: 2. Regrets: none on file.")
	assert_eq(_result(_won(2), 1).words, "Biggest group: 9. I have drawn a small graph.")
	assert_eq(_result(_won(2), 2).words, "Best chain: 4. I clapped. Quietly.")


func test_dull_numbers_are_never_mentioned() -> void:
	var run: LevelRun = _won(2)
	run.best_chain = 1
	var lost := LevelRun.new(0)
	for turn: int in 40:
		assert_false(_result(run, turn).words.begins_with("Best chain"))
		var line: Dictionary = CrewLines.result(lost, [false, false, false], 2, false, false, false, 0, turn)
		assert_false(line.words.begins_with("Biggest group"))


func test_the_captain_makes_an_excuse_one_time_in_five() -> void:
	for run: LevelRun in [_won(2), LevelRun.new(0)]:
		var excuses: int = 0
		for turn: int in 20:
			var line: Dictionary = _result(run, turn)
			if line.who == &"captain":
				excuses += 1
				assert_eq(line.words, "Exactly as I planned. Write that down!" if run.won else "I meant to do that!")
		assert_eq(excuses, 4)


func test_a_newly_beaten_dump_gives_the_news_instead() -> void:
	for turn: int in 5:
		var line: Dictionary = CrewLines.result(_won(2), [true, false, false], 9, false, false, true, 4, turn)
		assert_eq(line, Story.news(4))


func test_every_line_is_short_and_in_its_own_voice() -> void:
	var words: Dictionary[String, Array] = _words_in_the_game()
	for id: String in words:
		for row: Array in words[id]:
			assert_lte(row[2].length(), _LONGEST, id)
			assert_has(_MOODS[row[0]], row[1], id)
			if row[0] != &"captain" and id != "narrow_5":
				assert_false("!" in row[2], "only the captain shouts: " + id)
	for id: String in Story._MAIN:
		assert_between(Story._MAIN[id].size(), 4, 5, id)
	assert_between(Story._WELCOME_BACK.size(), 2, 4)
	assert_between(Story._TOILET.size(), 2, 4)


func test_the_words_match_the_script() -> void:
	if not FileAccess.file_exists(_SCRIPT):
		pending("the script is only kept on the computer it was written on")
		return
	var script: Dictionary[String, Array] = _words_in_the_script()
	# The title keeps the line it had. The script only suggests another one.
	script.erase("title")
	var game: Dictionary[String, Array] = _words_in_the_game()
	assert_gt(game.size(), 100)
	assert_eq(game.keys().filter(func(id: String) -> bool: return id not in script), [])
	for id: String in script:
		assert_eq(game.get(id, []), script[id], id)


func _forget() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.stars.clear()
	Settings.heard.clear()


func _beat(dumps: Array, with_toilet: bool = false) -> void:
	for dump: int in dumps:
		Settings.stars[dump] = [true, false, with_toilet]


## The new main chats on offer from the whole crew.
func _offers(count: int, heard: PackedStringArray) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for who: StringName in _CREW:
		var chat: Dictionary = Story.chat_for(who, count, heard)
		if chat:
			offers.append(chat)
	return offers


func _won(taps_left: int, with_toilet: bool = false) -> LevelRun:
	var run := LevelRun.new(taps_left, 1, with_toilet)
	run.core_out()
	if with_toilet:
		run.treasure_out()
	run.best_chain = 4
	return run


func _result(
		run: LevelRun, turn: int, is_flushed: bool = false, has_stayed: bool = false, spare_taps: int = 3
) -> Dictionary:
	return CrewLines.result(run, run.stars(spare_taps), 9, is_flushed, has_stayed, false, 0, turn)


## Everything Clause says over many results of the same kind.
func _words(
		run: LevelRun, is_flushed: bool = false, has_stayed: bool = false, spare_taps: int = 3
) -> Array[String]:
	var said: Array[String] = []
	for turn: int in 40:
		var line: Dictionary = _result(run, turn, is_flushed, has_stayed, spare_taps)
		if line.who == &"clause" and line.words not in said:
			said.append(line.words)
	said.sort()
	return said


func _set_of(kind: StringName, taps: int = 2) -> Array[String]:
	var words: Array[String] = []
	for row: Array in CrewLines._RESULTS[kind]:
		words.append(row[2].format({"taps": taps, "chain": 4, "group": 9}))
	words.sort()
	return words


func _words_in_the_game() -> Dictionary[String, Array]:
	var words: Dictionary[String, Array] = {}
	words.assign(Story._MAIN)
	words["first_back"] = Story._WELCOME_BACK
	words["toilet"] = Story._TOILET
	for who: StringName in _CREW:
		_number(words, "idle_" + who, Story._SPARE[who])
		_number(words, "after_" + who, Story._SPARE_AFTER_THE_END[who])
	for room: StringName in Story._EMPTY_ROOMS:
		_number(words, "room_" + room, Story._EMPTY_ROOMS[room])
	_number(words, "lit", Story._NEWS)
	_number(words, "intro", CrewLines._INTROS)
	words["intro_surprise"] = [CrewLines._SURPRISE]
	for id: StringName in CrewLines._HINTS:
		var row: Array = CrewLines._HINTS[id]
		words[String(id)] = [[row[0], row[1], row[2].replace("\n", " ")]]
	for kind: StringName in CrewLines._RESULTS:
		_number(words, kind, CrewLines._RESULTS[kind])
	words["excuse_win"] = [CrewLines._EXCUSE_WIN]
	words["excuse_loss"] = [CrewLines._EXCUSE_LOSS]
	return words


func _number(words: Dictionary[String, Array], prefix: String, rows: Array) -> void:
	for i: int in rows.size():
		words["%s_%d" % [prefix, i + 1]] = [rows[i]]


## Reads the tables in the script. A chat goes by its heading, and a single line by its own id.
func _words_in_the_script() -> Dictionary[String, Array]:
	var words: Dictionary[String, Array] = {}
	var heading: String = ""
	for text: String in FileAccess.get_file_as_string(_SCRIPT).split("\n"):
		if text.begins_with("### "):
			heading = text.trim_prefix("### ").strip_edges()
		if not text.begins_with("|"):
			continue
		var cells: Array = Array(text.trim_prefix("|").trim_suffix("|").split("|")).map(
				func(cell: String) -> String: return cell.strip_edges())
		for who: int in cells.size() - 2:
			if StringName(cells[who]) in _CREW:
				var id: String = heading if who == 0 else cells[0]
				words.get_or_add(id, []).append([StringName(cells[who]), StringName(cells[who + 1]), cells[who + 2]])
				break
	return words
