class_name Weapon
extends RefCounted
## What the player can do with a loose object. A knife or scissors stabs and works as
## a better pencil; something blunt hits, and breaks after a few blows.

## [code, sharp, damage from the front, number of blows (0 is unlimited), fits in his jacket]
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
## A knife flies straight, a waste bin does not.
const BLADE_SPEED := 16.0


## Code of the object, also the cause of death on the form.
static func id_of(item: ThrownItem) -> StringName:
	return STATS[item.kind][0]


static func is_blade(item: ThrownItem) -> bool:
	return STATS[item.kind][1]


static func damage_of(item: ThrownItem) -> float:
	return STATS[item.kind][2]


static func can_hide(item: ThrownItem) -> bool:
	return STATS[item.kind][4]


## Name for the player, in his language.
static func name_of(item: ThrownItem) -> String:
	return Texts.one("METHOD_" + String(id_of(item)).to_upper())


## Dealt another blow. True if it is broken afterwards.
static func wear(item: ThrownItem) -> bool:
	item.blows += 1
	var limit: int = STATS[item.kind][3]
	return limit > 0 and item.blows >= limit
