class_name Need
extends Resource
## What a need number on the NpcCard means: how often he leaves his desk for it.
## One data file per need in this folder; this is the only place where that
## translation lives. See "Dagindeling" in docs/ontwerp.md.

const FOLDER := "res://people/staff/needs/"

## The card field this need reads, for example &"coffee" (NpcCard.COFFEE).
@export var field: StringName = &""
## The errand he makes for it (people/staff/errands/<id>.tres).
@export var errand: StringName = &""
## Seconds between two outings, for card numbers 0 to 10 (eleven entries).
## Below 0: never. 0: as soon as he may leave his desk.
@export var seconds_between: PackedFloat32Array = PackedFloat32Array()

static var _all: Array[Need] = []


## All needs, read once from the folder.
static func all() -> Array[Need]:
	if _all.is_empty():
		var files := ResourceLoader.list_directory(FOLDER)
		files.sort()
		for file in files:
			if file.get_extension() in ["tres", "res"]:
				var need := load(FOLDER + file) as Need
				if need != null:
					_all.append(need)
	return _all


## Seconds between two outings at card number `number`; INF is never.
func interval(number: int) -> float:
	if seconds_between.is_empty():
		return INF
	var seconds := seconds_between[clampi(number, 0, seconds_between.size() - 1)]
	return INF if seconds < 0.0 else seconds
