class_name Clue
extends RefCounted
## One clue: a text and a test whether someone matches it.

enum Kind {
	TOP_COLOR, TOP_KIND, HAIR, GLASSES, FACIAL_HAIR, TROUSERS, HEADSET, TIE, LANYARD, NO_GLASSES,
	BEHAVIOUR, WORKPLACE, TITLE, NAME,
}

var kind: Kind
var text: String
## How much the dossier likes to use this one: 3 stands out at once, below zero
## is barely visible from a distance.
var weight: float

var _test: Callable


func _init(new_kind: Kind, new_text: String, new_weight: float, test: Callable) -> void:
	kind = new_kind
	text = new_text
	weight = new_weight
	_test = test


## Taken broadly: whoever resembles the description at playing distance counts.
func matches(profile: StaffProfile) -> bool:
	return _test.call(profile)
