class_name Items
extends Node
## Wat iemand bij zich heeft. Hang hem als child "Items" onder de speler of een
## Person. Voorwerpen zijn namen; wat er bestaat staat in NAMES,
## met de code van de tekst.

signal changed

const NAMES: Dictionary[StringName, String] = {
	&"wrench": "ITEM_WRENCH",
	&"gas_spring": "ITEM_GAS_SPRING",
	&"panel_key": "ITEM_PANEL_KEY",
	&"descaler": "ITEM_DESCALER",
	&"rat_poison": "ITEM_RAT_POISON",
	&"suds_bucket": "ITEM_SUDS_BUCKET",
	&"coffee_cup": "ITEM_COFFEE_CUP",
}

var held: Array[StringName] = []


## Geeft iemands voorwerpen, en maakt de node aan als die er nog niet is.
static func of(owner_node: Node) -> Items:
	var items := owner_node.get_node_or_null("Items") as Items
	if items == null:
		items = Items.new()
		items.name = "Items"
		owner_node.add_child(items)
	return items


## Naam voor de speler, in zijn taal.
static func name_of(item: StringName) -> String:
	return Texts.one(NAMES.get(item, item))


func has(item: StringName) -> bool:
	return held.has(item)


func add(item: StringName) -> void:
	if not held.has(item):
		held.append(item)
		changed.emit()


func remove(item: StringName) -> void:
	if held.has(item):
		held.erase(item)
		changed.emit()
