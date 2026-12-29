class_name RoundPay
extends Node
## What the round pays. A target always earns money. Extra victims do too, but
## only if no witness is still alive at departure.

const TARGET_FEE := 1000
## Bonus when a target died in an accident, or in the one from the plan.
const ACCIDENT_BONUS := 250
const PLAN_BONUS := 500
const EXTRA_FEE := 250

var assignment: Assignment
## Where the plans of this round are.
var setup: RoundSetup

## Bonus per target that is already gone.
var _bonuses: Array[int] = []
var _dead_backup: int = 0


func _enter_tree() -> void:
	PeopleEvents.person_died.connect(_on_person_died)


func _ready() -> void:
	assignment.target_eliminated.connect(_on_target_eliminated)


## What he gets if he leaves now.
func earnings() -> int:
	return _bonuses.size() * TARGET_FEE + _bonus() + (vacancies() * EXTRA_FEE if witnesses().is_empty() else 0)


## Extra victims. Hired guards do not count as staff.
func vacancies() -> int:
	return assignment.bystanders.size() - _dead_backup


## Everyone who saw the player do something and is still alive.
func witnesses() -> Array[Person]:
	var result: Array[Person] = []
	for watcher: Watcher in get_tree().get_nodes_in_group("watchers"):
		if watcher.saw_player and not watcher.person.health.is_dead:
			result.append(watcher.person)
	return result


## The invoice, line by line.
func bill(alarms: int, elapsed: float) -> Array[String]:
	var bonus := _bonus()
	var lines: Array[String] = [Texts.one("END_TARGETS", {"count": _bonuses.size(), "amount": Career.euros(_bonuses.size() * TARGET_FEE)})]
	if bonus > 0:
		lines.append(Texts.one("END_ACCIDENTS", {"count": _bonuses.filter(func(each: int) -> bool: return each > 0).size(),
				"amount": Career.euros(bonus)}))
	if vacancies() > 0:
		var seen := witnesses().size()
		lines.append(Texts.one("END_EXTRA", {"count": vacancies(), "amount": Career.euros(vacancies() * EXTRA_FEE)}) if seen == 0 \
				else Texts.one("END_EXTRA_LOST", {"count": vacancies(), "witnesses": seen}))
	var seconds := int(elapsed)
	lines.append_array([
		Texts.one("END_ALARMS", {"count": alarms}),
		Texts.one("END_TIME", {"time": "%d:%02d" % [seconds / 60, seconds % 60]}),
		Texts.one("END_PAID", {"amount": Career.euros(earnings())}),
	])
	return lines


func _bonus() -> int:
	return _bonuses.reduce(func(sum: int, each: int) -> int: return sum + each, 0)


func _on_person_died(person: Person, _cause: StringName) -> void:
	if person.is_in_group("backup"):
		_dead_backup += 1


func _on_target_eliminated(person: Person, cause: StringName) -> void:
	_bonuses.append(PLAN_BONUS if setup.plans.any(func(each: AccidentPlan) -> bool: return each.cause == cause and each.is_complete()) \
			else 0 if person.was_attacked() else ACCIDENT_BONUS)
