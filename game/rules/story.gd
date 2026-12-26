class_name Story
extends RefCounted
## The crew's story on the ship: what each rescued core switches on, and what everyone says.
## The words are copied from working-docs/crew-chats.md, so change them there first.

## Each core moves one place on by one level. Rooms go from dark (0) to lamp on (1) to everything on (2).
const STEPS: Array[StringName] = [
	&"bridge", &"engine", &"office", &"bathroom", &"lounge",
	&"bridge", &"engine", &"office", &"bathroom", &"lounge",
	&"hull", &"hull",
]
## The first chat is there from the start, and each dump brings its own. Its last line leads to the next dump.
## A line is who, mood and words.
const _MAIN: Dictionary[String, Array] = {
	"first": [
		[&"captain", &"proud", "Robbery! Somebody stole our spare cores. We're down to our last one!"],
		[&"clause", &"blank", "I am opening Claim 1. Where would a thief take them?"],
		[&"captain", &"smug", "To a rubbish dump. Try Tip of the Iceberg first. Just a hunch!"],
		[&"pip", &"amused", "Psst. He threw them out with the rubbish. Don't tell Clause."],
	],
	"dump_1": [
		[&"clause", &"blank", "The first core is home. Claim 1, so far: one thief. Captain, describe him."],
		[&"captain", &"smug", "Tall. Dashing. A truly magnificent moustache."],
		[&"pip", &"amused", "Feels like I've met him."],
		[&"clause", &"suspicious", "Somebody saw him run off with a sofa. Next stop: The Sofa Situation."],
	],
	"dump_2": [
		[&"clause", &"suspicious", "Claim 1, so far: one thief. But that was a lot of sofas. How did he carry them?"],
		[&"captain", &"sheepish", "There were two of him. No, nine! It was a gang!"],
		[&"pip", &"tired", "I was asleep on one of those sofas. I never heard a gang."],
		[&"captain", &"smug", "They wore slippers."],
		[&"clause", &"blank", "A gang has a leader. Leaders sit on thrones. Next stop: Throne Room."],
	],
	"dump_3": [
		[&"clause", &"blank", "Claim 1, so far: a gang in slippers. Today we looked for their leader's throne."],
		[&"captain", &"proud", "And we found hundreds! The gang has a king!"],
		[&"pip", &"tired", "Those are toilets."],
		[&"captain", &"smug", "Big gang. Long queue."],
		[&"clause", &"suspicious", "The king was out. He had packed his things in crates. Next stop: Crate Expectations."],
	],
	"dump_4": [
		[&"clause", &"blank", "Claim 1, so far: a gang and their king. Today we found their crates."],
		[&"captain", &"proud", "Crates? Only pirates use crates! It was never a gang. It was space pirates!"],
		[&"clause", &"delighted", "The pirate form. I have waited years. Step one: check every box."],
		[&"pip", &"alarmed", "Boxes? What boxes? I've never owned a box."],
		[&"captain", &"proud", "Pirates fight, so they need helmets! Next stop: Heads Will Roll!"],
	],
	"dump_5": [
		[&"clause", &"blank", "Claim 1, so far: space pirates took our cores. Today we found their helmets."],
		[&"captain", &"proud", "Pirate helmets! Didn't I say it was pirates?"],
		[&"pip", &"amused", "This one smells of your moustache wax."],
		[&"captain", &"sheepish", "Pirates have standards."],
		[&"clause", &"suspicious", "It also smells of rocket fuel. Next stop: Not Rocket Science."],
	],
	"dump_6": [
		[&"clause", &"suspicious", "Claim 1, so far: space pirates. Today's core has a tag. It says, 'Chuck away'."],
		[&"captain", &"proud", "The pirates know my name!"],
		[&"clause", &"delighted", "They left a space in the middle. So they are space pirates."],
		[&"pip", &"tired", "It's not rocket science, you two."],
		[&"clause", &"blank", "On the back it says, 'Now do the bathroom.' Next stop: Bathroom Break."],
	],
	"dump_7": [
		[&"clause", &"suspicious", "Claim 1, so far: pirates who write tags. Today's tag has a tiny moustache on every i."],
		[&"pip", &"amused", "Same as the sign on our bathroom. 'Captain first'."],
		[&"captain", &"sheepish", "The pirates have used our bathroom? The monsters!"],
		[&"pip", &"tired", "So that's who never changes the loo roll."],
		[&"clause", &"blank", "There are crisps on the tag. Crisps mean a sofa. Next stop: Couch Potatoes."],
	],
	"dump_8": [
		[&"clause", &"suspicious", "Claim 1, so far: pirates who eat crisps. But this tag is in your writing, Captain."],
		[&"captain", &"sheepish", "The pirates stole my handwriting!"],
		[&"clause", &"blank", "Then please sign here, so that I can compare."],
		[&"captain", &"smug", "I can't. It's been stolen."],
		[&"clause", &"suspicious", "A thief like that would hide in a crowd. Next stop: Flush Hour."],
	],
	"dump_9": [
		[&"clause", &"blank", "People at Flush Hour saw the thief. Tall, dashing, magnificent moustache. I drew him."],
		[&"captain", &"proud", "What a handsome brute! I've never seen him before."],
		[&"pip", &"amused", "Want to borrow a mirror?"],
		[&"clause", &"suspicious", "It is you, Captain. There are no pirates. You threw away the cores."],
		[&"captain", &"sheepish", "They fell out! Blame gravity! I'll prove it! Next stop: Gravity Always Wins!"],
	],
	"dump_10": [
		[&"clause", &"suspicious", "Claim 1, so far: the captain did it. He blames gravity. Gravity does not write tags."],
		[&"captain", &"sheepish", "All right, I had a clear-out! But the box said 'Old stuff'!"],
		[&"clause", &"suspicious", "Then who wrote on the box?"],
		[&"pip", &"alarmed", "Is that my kettle over there? I think that's my kettle."],
		[&"captain", &"smug", "The box is in a trunk! Let's go and read it! Next stop: Junk in the Trunk!"],
	],
	"dump_11": [
		[&"clause", &"suspicious", "Claim 1, so far: the captain threw out a box. Here it is. Pip wrote 'Old stuff' on it."],
		[&"pip", &"alarmed", "They were old. They were stuff. Who approved the clear-out, anyway?"],
		[&"clause", &"suspicious", "The form has my stamp. I did not read it. I now suspect myself."],
		[&"captain", &"proud", "So all three of us did it! What teamwork!"],
		[&"pip", &"tired", "One core to go. It's with everything else he threw out. Next stop: The Big Clear-Out."],
	],
	"dump_12": [
		[&"clause", &"blank", "Every core is home. Claim 1, at last: we all did it. The form has room for one name."],
		[&"pip", &"amused", "Ship's running. Tea's hot. Let's say pirates."],
		[&"clause", &"delighted", "Pirates. Claim 1 is closed. This time, I read the form."],
		[&"captain", &"proud", "Splendid! Now, this ship's a mess. Time for a big clear-out!"],
	],
}
## Told in place of the first chat to a player who already has some cores.
const _WELCOME_BACK: Array[Array] = [
	[&"captain", &"proud", "Welcome back! Lovely work on those stolen cores. Stolen by somebody else, I mean!"],
	[&"clause", &"blank", "I am opening Claim 1. It is late. It was too dark to find the form."],
	[&"pip", &"amused", "Psst. He threw them out himself. It was bin day. Don't tell Clause."],
]
const _TOILET: Array[Array] = [
	[&"captain", &"proud", "My golden toilet! Home at last!"],
	[&"clause", &"suspicious", "It has a tag. 'Bin this. It does not match the towels.'"],
	[&"captain", &"sheepish", "Well, it didn't."],
	[&"pip", &"amused", "Put that in the file, Clause."],
]
## Short lines for when there is nothing new to tell. They play in order, as some answer the one before.
const _SPARE: Dictionary[StringName, Array] = {
	&"captain": [
		[&"captain", &"proud", "I'm steering. The ship is parked, which makes it much harder."],
		[&"captain", &"smug", "You've found my good side. It goes all the way round."],
		[&"captain", &"sheepish", "What button? I didn't press a button."],
		[&"captain", &"proud", "That's a bin on my hat. It's a very old family bin."],
		[&"captain", &"smug", "This medal is for bravery in a bathroom. Don't ask."],
		[&"captain", &"proud", "You asked! It was dark, and there was no paper."],
		[&"captain", &"smug", "I never lose things. I put them very far away."],
		[&"captain", &"sheepish", "You never saw me near the rubbish chute. We agreed on that."],
	],
	&"pip": [
		[&"pip", &"tired", "Hot drink. One quiet hour. Here goes."],
		[&"pip", &"tired", "Nearly had a sip there."],
		[&"pip", &"amused", "I fixed it with tape. It's mostly tape now."],
		[&"pip", &"alarmed", "It's quiet. Why is it quiet? What's he done?"],
		[&"pip", &"alarmed", "Have you seen my pencil? I had it a minute ago."],
		[&"pip", &"amused", "If it rattles, it's working. If it stops, run."],
		[&"pip", &"tired", "Tea's cold. Fine. It's iced tea now."],
	],
	&"clause": [
		[&"clause", &"blank", "You have tapped me. I have written it down."],
		[&"clause", &"suspicious", "You have tapped me again. A pattern is forming."],
		[&"clause", &"delighted", "That is enough taps to fill a form. Thank you."],
		[&"clause", &"blank", "This is not a broom cupboard. The broom is visiting."],
		[&"clause", &"suspicious", "The mop knows something."],
		[&"clause", &"delighted", "I read every word of every form. It is my best feature."],
		[&"clause", &"blank", "Somebody told me a joke once. I have filed it."],
	],
}
const _SPARE_AFTER_THE_END: Dictionary[StringName, Array] = {
	&"captain": [
		[&"captain", &"proud", "We've all learned a valuable lesson. I forget which."],
		[&"captain", &"smug", "Pirates, eh? Dreadful people. Lovely slippers."],
		[&"captain", &"sheepish", "What box by the door? It's just resting."],
	],
	&"pip": [
		[&"pip", &"amused", "Hot tea. Quiet engine. Give it a minute."],
		[&"pip", &"tired", "New label on the core box. It says, 'Captain, no.'"],
		[&"pip", &"alarmed", "He's humming. He only hums near the bins."],
	],
	&"clause": [
		[&"clause", &"delighted", "I now read every form twice. The second time is for fun."],
		[&"clause", &"suspicious", "The pirates have not answered my letter. How rude."],
		[&"clause", &"blank", "Claim 2 is open. Nothing has happened yet. I like to be early."],
	],
}
## What Pip says about the rooms where nobody lives.
const _EMPTY_ROOMS: Dictionary[StringName, Array] = {
	&"lounge": [
		[&"pip", &"tired", "I'd like a lamp with blobs in it. Something here should be calm."],
		[&"pip", &"amused", "Room for a disco ball. The captain says he can't dance. He's right."],
		[&"pip", &"alarmed", "A jukebox would fit there. Then he'd sing. No jukebox."],
	],
	&"bathroom": [
		[&"pip", &"tired", "Room for a bath here. I'd fall asleep in it. That's the plan."],
		[&"pip", &"amused", "Something's missing. It's gold. It flushes. The captain misses it terribly."],
		[&"pip", &"amused", "A rubber duck would help. Somebody sensible to talk to."],
	],
}
## What each core switched on, from the first to the twelfth.
const _NEWS: Array[Array] = [
	[&"clause", &"blank", "The bridge lamps are on. Come and look. The captain is already posing."],
	[&"clause", &"blank", "The engine room has light. Pip has asked me to turn it off again."],
	[&"clause", &"delighted", "My office has a light bulb. The broom and I are delighted."],
	[&"clause", &"blank", "The bathroom has light. Come and look. Please knock first."],
	[&"clause", &"delighted", "The lounge has a lamp. Lounging may now begin. I have made a timetable."],
	[&"clause", &"blank", "The bridge screens work. The star map says we are here. I checked. We are."],
	[&"clause", &"suspicious", "The engine room fans and pipes are running. Nobody will say where to."],
	[&"clause", &"delighted", "My evidence board is lit up. All the string leads to more string."],
	[&"clause", &"suspicious", "The bathroom has hot water and a lit mirror. The robot in it keeps staring."],
	[&"clause", &"blank", "The lounge has a television and fairy lights. The fairies must sign in."],
	[&"clause", &"delighted", "The portholes and our name sign are lit. Space can now see in. I have waved."],
	[&"clause", &"delighted", "The engines are on. The whole ship is humming. I do not know the tune."],
]


static func is_beaten(dump: int) -> bool:
	return Settings.stars_for(dump)[0]


## How many cores are home. The dumps count in any order.
static func beaten_count() -> int:
	return range(Dumps.ALL.size()).filter(is_beaten).size()


static func has_toilet() -> bool:
	return range(Dumps.ALL.size()).any(func(dump: int) -> bool: return Settings.stars_for(dump)[2])


## How many dumps are beaten without a gap, counted from the first. Each one has its part of the story.
static func chapters() -> int:
	var dump: int = 0
	while dump < Dumps.ALL.size() and is_beaten(dump):
		dump += 1
	return dump


## The dump that the story leads to: the first one not beaten yet, or a Surprise Pile once all are.
static func next_dump() -> int:
	var dump: int = chapters()
	return dump if dump < Dumps.ALL.size() else Dumps.SURPRISE


## Dumps open one at a time, so that each chat is about the dump just played.
## One that already has stars stays open, as older versions let the player pick any dump.
static func is_open(dump: int) -> bool:
	return dump == Dumps.SURPRISE or dump <= chapters() or Settings.stars_for(dump).has(true)


## Where "Next pile" leads: the dump after this one, or the next in the story if that one is still locked.
static func dump_after(dump: int) -> int:
	if dump == Dumps.SURPRISE:
		return dump
	return dump + 1 if dump + 1 < Dumps.ALL.size() and is_open(dump + 1) else next_dump()


static func room_level(room: StringName, count: int) -> int:
	return STEPS.slice(0, count).count(room)


## True until the ship has told the newest part of the story.
static func has_new_chapter(reached: int, heard: PackedStringArray) -> bool:
	return reached > 0 and "dump_%d" % reached not in heard


## What the newest core switched on.
static func news(count: int) -> Dictionary:
	return as_line(_NEWS[count - 1]) if count > 0 and count <= _NEWS.size() else {}


## The oldest main chat not heard yet, but only if this person starts it.
## Reached is how many dumps are beaten without a gap.
static func chat_for(who: StringName, reached: int, heard: PackedStringArray) -> Dictionary:
	for chapter: int in mini(reached + 1, _MAIN.size()):
		var id: String = _MAIN.keys()[chapter]
		if id not in heard:
			var is_late: bool = id == "first" and beaten_count() > 0
			var chat: Dictionary = _as_chat(id, chapter, _WELCOME_BACK if is_late else _MAIN[id])
			return chat if chat.who == who else {}
	return {}


static func toilet_chat(is_home: bool, heard: PackedStringArray) -> Dictionary:
	return _as_chat("toilet", 0, _TOILET) if is_home and "toilet" not in heard else {}


static func spare_line(who: StringName, turn: int, heard: PackedStringArray) -> Dictionary:
	var lines: Array = (_SPARE_AFTER_THE_END if "dump_12" in heard else _SPARE)[who]
	return as_line(lines[turn % lines.size()])


## Empty for a room where somebody lives.
static func room_line(room: StringName, turn: int) -> Dictionary:
	if room not in _EMPTY_ROOMS:
		return {}
	var lines: Array = _EMPTY_ROOMS[room]
	return as_line(lines[turn % lines.size()])


static func as_line(row: Array) -> Dictionary:
	return {"who": row[0], "mood": row[1], "words": row[2]}


## The heading says which dump a chat is about. Chapter 0 belongs to none.
static func _as_chat(id: String, chapter: int, rows: Array) -> Dictionary:
	var heading: String = "Back from " + Dumps.named(chapter - 1) if chapter > 0 else ""
	return {"id": id, "who": rows[0][0], "heading": heading, "lines": rows.map(as_line)}
