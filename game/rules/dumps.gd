class_name Dumps
extends RefCounted
## The rubbish dumps to play through, from easy to hard. Plain data only.

## Taps is how many the player gets. Spare is how many must be left for the second star.
## Beam is the height of the rescue beam's middle, and reach is how far it stretches in.
const ALL: Array[Dictionary] = [
	{"name": "Tip of the Iceberg", "seed": 204, "taps": 12, "spare": 4, "beam": 1.6, "reach": 0.8, "theme": 0},
	{"name": "The Sofa Situation", "seed": 236, "taps": 12, "spare": 4, "beam": 1.6, "reach": 0.8, "theme": 1},
	{"name": "Throne Room", "seed": 271, "taps": 11, "spare": 4, "beam": 1.6, "reach": 0.7, "theme": 2},
	{"name": "Crate Expectations", "seed": 302, "taps": 11, "spare": 4, "beam": 1.6, "reach": 0.6, "theme": 3},
	{"name": "Heads Will Roll", "seed": 332, "taps": 10, "spare": 3, "beam": 1.6, "reach": 0.5, "theme": 0},
	{"name": "Not Rocket Science", "seed": 352, "taps": 10, "spare": 3, "beam": 1.6, "reach": 0.5, "theme": 1},
	{"name": "Bathroom Break", "seed": 388, "taps": 10, "spare": 3, "beam": 2.5, "reach": 0.5, "theme": 2},
	{"name": "Couch Potatoes", "seed": 417, "taps": 10, "spare": 3, "beam": 2.5, "reach": 0.5, "theme": 3},
	{"name": "Flush Hour", "seed": 441, "taps": 10, "spare": 3, "beam": 3.0, "reach": 0.4, "theme": 0},
	{"name": "Gravity Always Wins", "seed": 482, "taps": 9, "spare": 3, "beam": 3.0, "reach": 0.4, "theme": 1},
	{"name": "Junk in the Trunk", "seed": 522, "taps": 9, "spare": 3, "beam": 3.4, "reach": 0.3, "theme": 2},
	{"name": "The Big Clear-Out", "seed": 553, "taps": 9, "spare": 3, "beam": 3.4, "reach": 0.3, "theme": 3},
]
## A random pile, for playing as long as you like.
const SURPRISE: int = -1
const THEMES: int = 4


static func named(index: int) -> String:
	return "Surprise Pile" if index == SURPRISE else ALL[index].name


static func has_next(index: int) -> bool:
	return index == SURPRISE or index + 1 < ALL.size()
