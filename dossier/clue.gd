class_name Clue
extends RefCounted
## Eén aanwijzing: een tekst en een test of iemand eraan voldoet.

enum Kind {
	TOP_COLOR, TOP_KIND, HAIR, GLASSES, FACIAL_HAIR, TROUSERS, HEADSET, TIE, LANYARD, NO_GLASSES,
	BEHAVIOUR, WORKPLACE, TITLE, NAME,
}

var kind: Kind
var text: String
## Hoe graag het dossier deze gebruikt: 3 valt direct op, onder nul
## is van een afstand nauwelijks te zien.
var weight: float

var _test: Callable


func _init(new_kind: Kind, new_text: String, new_weight: float, test: Callable) -> void:
	kind = new_kind
	text = new_text
	weight = new_weight
	_test = test


## Ruim opgevat: wie op speelafstand op de omschrijving lijkt, telt mee.
func matches(profile: StaffProfile) -> bool:
	return _test.call(profile)
