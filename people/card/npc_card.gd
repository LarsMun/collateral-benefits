@tool
class_name NpcCard
extends Resource
## What drives someone, as a data file: needs, traits, whims and tempo, each 0 to
## 10. Three layers: the default card (DEFAULT, no empty fields), the role's card
## (StaffRole.card) and a personal card. The most specific filled-in field wins;
## an empty field takes the value of the layer above. See "NPC-kaart" in
## docs/ontwerp.md. What a number means is decided where it is used.

const DEFAULT_PATH := "res://people/card/default_card.tres"

const COFFEE := &"coffee"
const SMOKING := &"smoking"
const TOILET := &"toilet"
const BREAKS := &"breaks"
const PANICKER := &"panicker"
const TALKER := &"talker"
const WHIMS := &"whims"
const TEMPO := &"tempo"
## Every field of the card.
const FIELDS: Array[StringName] = [COFFEE, SMOKING, TOILET, BREAKS, PANICKER, TALKER, WHIMS, TEMPO]

@export_group("Needs")
## How much he wants coffee. 0: never.
@export var coffee: CardValue
## How much he wants to smoke. 0: never.
@export var smoking: CardValue
## How often he needs the toilet. 0: never.
@export var toilet: CardValue
## How much he wants a break. 0: never.
@export var breaks: CardValue

@export_group("Traits")
## How easily he panics. 0: not at all.
@export var panicker: CardValue
## How much he talks. 0: not at all.
@export var talker: CardValue

@export_group("Behaviour")
## How far he strays from his settings. 0: like clockwork, 10: hardly predictable.
@export var whims: CardValue
## How fast he does things. 0: dawdler, 5: normal, 10: in a hurry.
@export var tempo: CardValue

static var _default: NpcCard


## The default card, the top layer.
static func default_card() -> NpcCard:
	if _default == null:
		_default = load(DEFAULT_PATH) as NpcCard
	return _default


## The value of `field` for someone with this role card and personal card (either
## may be null). Personal goes before role, role before the default card.
## A random field gives the same value for the same seed.
static func resolve(field: StringName, seed: int, role: NpcCard = null, personal: NpcCard = null) -> int:
	if field not in FIELDS:
		push_error("NpcCard has no field %s" % field)
		return 0
	for layer: NpcCard in [personal, role, default_card()]:
		var filled := layer.entry(field) if layer != null else null
		if filled != null:
			return filled.number(field, seed)
	push_error("The default card leaves %s empty" % field)
	return 0


## What this card itself fills in for `field`; null when it is empty.
func entry(field: StringName) -> CardValue:
	return get(field) as CardValue
