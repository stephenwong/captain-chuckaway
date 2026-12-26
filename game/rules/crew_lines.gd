class_name CrewLines
extends RefCounted
## What the crew say around a dump: before it, in the hints and on the results.
## The words are copied from working-docs/crew-chats.md, so change them there first.

## The captain makes an excuse on the last of every this many results.
const _EXCUSE_EVERY: int = 5
## Smaller numbers than these are too dull to mention.
const _LEAST_CHAIN: int = 2
const _LEAST_GROUP: int = 3
## A line is who, mood and words.
const _INTROS: Array[Array] = [
	[&"captain", &"proud", "Never been here in my life! Mind the wobbly step."],
	[&"captain", &"smug", "Stolen sofas, how shocking! Avoid the left one. It squeaks."],
	[&"captain", &"proud", "A room fit for a king! Don't sit down. Nothing's plumbed in."],
	[&"captain", &"smug", "What stylish crates! Whoever threw them out must be a genius."],
	[&"captain", &"proud", "Helmets! So the thieves had heads. I'm rather good at this."],
	[&"captain", &"sheepish", "Who'd throw away a perfectly good rocket? Don't answer that."],
	[&"captain", &"proud", "You go ahead. A captain never needs the bathroom. Is it far?"],
	[&"captain", &"smug", "I'd help, but these sofas need testing. It may take all day."],
	[&"captain", &"smug", "Flush hour! It's always this busy. So I'm told."],
	[&"captain", &"proud", "Gravity always wins? I've asked for a rematch!"],
	[&"captain", &"sheepish", "That's my trunk! Just read the box. Don't look at anything else!"],
	[&"captain", &"sheepish", "The big clear-out. My finest work! Let's never speak of it again."],
]
const _SURPRISE: Array = [&"captain", &"smug", "A surprise pile! I saw it coming, of course."]
const _HINTS: Dictionary[StringName, Array] = {
	&"hint_tap": [&"pip", &"tired", "3 or more matching bits touching?\nTap them. Stand back."],
	&"help_1": [&"pip", &"tired", "Bright junk is ready. Dull junk isn't. I know how it feels."],
	&"help_2": [&"pip", &"amused", "Hold a group to see which way it pulls. My arrow, not the captain's."],
	&"help_3": [&"pip", &"amused", "Drag to look around for the captain's toilet. Keep it off the hatch."],
}
const _RESULTS: Dictionary[StringName, Array] = {
	&"win": [
		[&"clause", &"blank", "Core recovered. Taps left: {taps}. Regrets: none on file."],
		[&"clause", &"delighted", "Biggest group: {group}. I have drawn a small graph."],
		[&"clause", &"delighted", "Best chain: {chain}. I clapped. Quietly."],
		[&"clause", &"blank", "One core, slightly dusty. Like the rest of us."],
		[&"clause", &"delighted", "The core is safe. I have stamped it. It tickled."],
		[&"clause", &"suspicious", "Core in good order. Junk in no order at all."],
	],
	&"perfect": [
		[&"clause", &"suspicious", "No faults found. I have checked twice. I am upset."],
		[&"clause", &"delighted", "Three stars. I have run out of boxes to tick."],
		[&"clause", &"delighted", "Three stars. This calls for my other tie. It is also purple."],
		[&"clause", &"blank", "Nothing to complain about. I have complained about that."],
		[&"clause", &"delighted", "Core and toilet saved. Taps left: {taps}. I need to sit down."],
	],
	&"saved": [
		[&"clause", &"delighted", "One core. One golden toilet. At last, an interesting form."],
		[&"clause", &"blank", "Toilet aboard. Value: high. Seat: chilly."],
		[&"clause", &"suspicious", "The toilet is evidence. Nobody may sit on the evidence."],
		[&"clause", &"delighted", "Core safe. Toilet safe. I have saluted one of them."],
		[&"clause", &"suspicious", "The toilet is engraved. 'To the captain, from the captain.'"],
	],
	&"narrow": [
		[&"clause", &"delighted", "Taps left: none. I wrote 'phew' on an official form."],
		[&"clause", &"suspicious", "The very last tap. My aerial has gone curly."],
		[&"clause", &"blank", "Core safe. Nothing to spare. I may now blink."],
		[&"clause", &"delighted", "Every tap used. None wasted. That is my kind of sum."],
		[&"clause", &"delighted", "Just in time! That was this year's exclamation mark."],
	],
	&"loss": [
		[&"clause", &"blank", "The core is not lost. We know exactly where it is."],
		[&"clause", &"blank", "I have filed this under 'Nearly'. It is my favourite drawer."],
		[&"clause", &"suspicious", "I blame the pile. I have sent it a stern letter."],
		[&"clause", &"delighted", "Biggest group: {group}. That is going on my wall."],
		[&"clause", &"blank", "You may have another go. There is no form for it. I looked."],
	],
	&"flushed": [
		[&"clause", &"delighted", "Core safe. The toilet flushed itself. Very efficient."],
		[&"clause", &"suspicious", "Core safe. The toilet took the wrong door. The beam waited up."],
		[&"clause", &"blank", "Core recovered. The toilet is on holiday. It will be back next time."],
		[&"clause", &"blank", "The toilet went down a drain. Now it knows how that feels."],
	],
}
const _EXCUSE_WIN: Array = [&"captain", &"smug", "Exactly as I planned. Write that down!"]
const _EXCUSE_LOSS: Array = [&"captain", &"sheepish", "I meant to do that!"]


## The captain introduces a dump, unless Pip is giving the first lesson.
static func before(dump: int, is_first: bool) -> Dictionary:
	if is_first:
		return {}
	return Story.as_line(_SURPRISE if dump == Dumps.SURPRISE else _INTROS[dump])


## Pip's words beside the pointing hand (hint_tap) and in How to play (help_1 to help_3).
static func hint(id: StringName) -> Dictionary:
	return Story.as_line(_HINTS[id])


## Stars are those won on this try. Count is the cores now home, and turn is the results shown before this one.
static func result(
		run: LevelRun, stars: Array[bool], biggest_group: int, is_flushed: bool, has_stayed: bool,
		is_newly_beaten: bool, count: int, turn: int
) -> Dictionary:
	if is_newly_beaten:
		return Story.news(count)
	if turn % _EXCUSE_EVERY == _EXCUSE_EVERY - 1:
		return Story.as_line(_EXCUSE_WIN if run.won else _EXCUSE_LOSS)
	var rows: Array = _RESULTS[_set_for(run, stars, is_flushed, has_stayed)].filter(func(row: Array) -> bool:
		var is_dull_chain: bool = "{chain}" in row[2] and run.best_chain < _LEAST_CHAIN
		var is_dull_group: bool = "{group}" in row[2] and biggest_group < _LEAST_GROUP
		return not is_dull_chain and not is_dull_group)
	# Excuses are left out of the count, or they would always hide the same line of a set.
	var line: Dictionary = Story.as_line(rows[(turn - turn / _EXCUSE_EVERY) % rows.size()])
	line.words = line.words.format({"taps": run.taps_left, "chain": run.best_chain, "group": biggest_group})
	return line


static func _set_for(run: LevelRun, stars: Array[bool], is_flushed: bool, has_stayed: bool) -> StringName:
	if not run.won:
		return &"loss"
	if stars.count(true) == 3:
		return &"perfect"
	if is_flushed:
		return &"flushed"
	if run.treasure_saved:
		return &"saved"
	return &"narrow" if run.taps_left == 0 and not has_stayed else &"win"
