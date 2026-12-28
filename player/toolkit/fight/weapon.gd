class_name Weapon
extends RefCounted
## Wat de speler met een los voorwerp kan. Een mes of schaar steekt en werkt als
## een beter potlood; iets stomps slaat, en gaat na een paar klappen kapot.

## [code, scherp, schade van voren, aantal klappen (0 is onbeperkt), past in zijn jas]
const STATS: Dictionary[ThrownItem.Kind, Array] = {
	ThrownItem.Kind.CAKE_KNIFE: [&"cake_knife", true, 100.0, 0, true],
	ThrownItem.Kind.SCREWDRIVER: [&"screwdriver", true, 70.0, 0, true],
	ThrownItem.Kind.SCISSORS: [&"scissors", true, 70.0, 0, true],
	ThrownItem.Kind.MUG: [&"mug", false, 50.0, 1, true],
	ThrownItem.Kind.STAPLER: [&"stapler", false, 45.0, 4, true],
	ThrownItem.Kind.BINDER: [&"binder", false, 40.0, 4, false],
	ThrownItem.Kind.KEYBOARD: [&"keyboard", false, 50.0, 2, false],
	ThrownItem.Kind.PLANT: [&"plant", false, 60.0, 1, false],
	ThrownItem.Kind.BIN: [&"bin", false, 45.0, 4, false],
}
const BLADES: Array[StringName] = [&"cake_knife", &"screwdriver", &"scissors"]
const THROW_DAMAGE := 60.0
## Een mes vliegt recht, een prullenbak niet.
const BLADE_SPEED := 16.0


## Code van het voorwerp, ook de doodsoorzaak op het formulier.
static func id_of(item: ThrownItem) -> StringName:
	return STATS[item.kind][0]


static func is_blade(item: ThrownItem) -> bool:
	return STATS[item.kind][1]


static func damage_of(item: ThrownItem) -> float:
	return STATS[item.kind][2]


static func can_hide(item: ThrownItem) -> bool:
	return STATS[item.kind][4]


## Naam voor de speler, in zijn taal.
static func name_of(item: ThrownItem) -> String:
	return Texts.one("METHOD_" + String(id_of(item)).to_upper())


## Weer een klap gegeven. Waar als het daarna kapot is.
static func wear(item: ThrownItem) -> bool:
	item.blows += 1
	var limit: int = STATS[item.kind][3]
	return limit > 0 and item.blows >= limit
