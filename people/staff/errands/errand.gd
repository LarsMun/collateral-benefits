class_name Errand
extends Resource
## An outing to a Spot: where, how long and what he does there. One data file per
## errand in this folder; the file name is its id (coffee.tres is &"coffee").
## A new errand is a new file, no code.

const FOLDER := "res://people/staff/errands/"

## The kind of place he goes to.
@export var kind: Spot.Kind = Spot.Kind.COFFEE
## Shortest stay in seconds.
@export var min_seconds: float = 5.0
## Longest stay in seconds. Equal to the minimum: always exactly that long.
@export var max_seconds: float = 5.0
## What he does there.
@export var action: CharacterLook.Action = CharacterLook.Action.IDLE

static var _all: Dictionary[StringName, Errand] = {}
static var _is_read: bool = false


## All errands by id, read once from the folder.
static func all() -> Dictionary[StringName, Errand]:
	if not _is_read:
		_is_read = true
		_all = read_folder(FOLDER)
	return _all


## Reads every errand in `folder`, by file name. ResourceLoader.list_directory also
## sees the files in an exported build, where they are converted and remapped.
## An empty result is an error: without errands nobody leaves his desk.
static func read_folder(folder: String) -> Dictionary[StringName, Errand]:
	var found: Dictionary[StringName, Errand] = {}
	for file in ResourceLoader.list_directory(folder):
		if file.get_extension() in ["tres", "res"]:
			var errand := load(folder.path_join(file)) as Errand
			if errand != null:
				found[StringName(file.get_basename())] = errand
	if found.is_empty():
		push_error("No errands found in %s: staff have nowhere to go." % folder)
	return found


## The errand with this id, or null.
static func named(id: StringName) -> Errand:
	return all().get(id)


## How long he stays at `spot`. A spot with its own duration overrules the errand.
## A fixed duration draws no random number, so a seed gives the same day as before.
func seconds_at(spot: Spot) -> float:
	var low := min_seconds
	var high := max_seconds
	if spot != null and spot.max_seconds > 0.0:
		low = spot.min_seconds
		high = spot.max_seconds
	return low if high <= low else randf_range(low, high)
