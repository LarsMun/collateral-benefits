class_name Items
extends Node
## What someone carries. Hang it as child "Items" under the player or a
## Person. Items are names; what exists is listed in NAMES,
## with the code of its text.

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

## Whatever hands out an item joins this group and answers `provides(item) -> bool`.
const SOURCES := &"item_sources"

var held: Array[StringName] = []


## Returns someone's items, and creates the node if it does not exist yet.
static func of(owner_node: Node) -> Items:
	var items := owner_node.get_node_or_null("Items") as Items
	if items == null:
		items = Items.new()
		items.name = "Items"
		owner_node.add_child(items)
	return items


## Can someone get this item somewhere in the level? Asks everything in SOURCES.
static func can_be_got(tree: SceneTree, item: StringName) -> bool:
	return tree.get_nodes_in_group(SOURCES).any(func(source: Node) -> bool:
		return source.has_method(&"provides") and source.call(&"provides", item))


## Name for the player, in his language.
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
