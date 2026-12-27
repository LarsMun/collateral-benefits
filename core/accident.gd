class_name Accident
extends Node3D
## Basis voor elk ongeval. Regelt de opbouw: op scherp, aanloop, bijna-moment,
## klap. Maak per ongeval een subklasse en vul de _on_-functies in.

enum Phase { IDLE, ARMED, BUILDUP, NEAR_MISS, STRIKE, DONE }

## Oorzaak voor de ongevallenmelding.
@export var cause: StringName = &"accident"
## Tijd tussen de aanleiding en de klap. Hierin ziet de speler het aankomen.
@export var buildup_time: float = 1.2
## Zo vaak gaat het eerst nog net goed.
@export var near_misses: int = 1

var phase: Phase = Phase.IDLE

@onready var _near_misses_left: int = near_misses


func arm() -> void:
	if phase == Phase.IDLE:
		_set_phase(Phase.ARMED)


func disarm() -> void:
	if phase != Phase.STRIKE and phase != Phase.DONE:
		_set_phase(Phase.IDLE)


## Het slachtoffer zet het ongeval zelf in gang.
func trigger(victim: Node3D) -> void:
	if phase != Phase.ARMED:
		return
	_set_phase(Phase.BUILDUP)
	_on_buildup(victim)
	await get_tree().create_timer(buildup_time, false, true).timeout
	if phase != Phase.BUILDUP:
		return # intussen onschadelijk gemaakt
	if not _is_alive(victim) or not _in_reach(victim):
		_set_phase(Phase.ARMED)
		return
	if _near_misses_left > 0:
		_near_misses_left -= 1
		_set_phase(Phase.NEAR_MISS)
		_on_near_miss(victim)
		_set_phase(Phase.ARMED)
		return
	_strike(victim)


## Meteen raak, zonder aanloop of bijna-moment. Voor wie er uitglijdend in
## belandt, of als een ander ongeval dit in gang zet.
func strike_now(victim: Node3D) -> void:
	if phase in [Phase.ARMED, Phase.BUILDUP] and _is_alive(victim):
		_strike(victim)


# --- In te vullen per ongeval ---

func _on_buildup(_victim: Node3D) -> void:
	pass


func _on_near_miss(_victim: Node3D) -> void:
	pass


func _on_strike(_victims: Array[Node3D]) -> void:
	pass


## Onwaar als het slachtoffer op tijd is weggelopen.
func _in_reach(_victim: Node3D) -> bool:
	return true


## Iedereen die geraakt wordt. Standaard alleen wie het in gang zette.
func _find_victims(victim: Node3D) -> Array[Node3D]:
	return [victim]


# --- Intern ---

func _strike(victim: Node3D) -> void:
	_set_phase(Phase.STRIKE)
	var victims: Array[Node3D] = []
	for body in _find_victims(victim):
		if _is_alive(body):
			victims.append(body)
	_on_strike(victims)
	for body in victims:
		Health.of(body).take_damage(INF, cause)
	Events.accident_struck.emit(self, victims)
	_set_phase(Phase.DONE)


func _set_phase(new_phase: Phase) -> void:
	if phase != new_phase:
		phase = new_phase
		Events.accident_phase_changed.emit(self, phase)


## Zonder type, want het slachtoffer kan al opgeruimd zijn.
func _is_alive(body: Variant) -> bool:
	return is_instance_valid(body) and Health.of(body) != null and not Health.of(body).is_dead
