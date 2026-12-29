class_name StaffSpawner
extends Node3D
## At the start of a round distributes the staff over the floor and
## then sends PeopleEvents.staff_ready. The same seed gives the same staff.

const PERSON := preload("res://people/person.tscn")
const SPECIAL: Array[StaffProfile.Personality] = [
	StaffProfile.Personality.COFFEE,
	StaffProfile.Personality.SMOKER,
	StaffProfile.Personality.TALKER,
	StaffProfile.Personality.PANICKER,
]
## This many personalities occur twice. The rest are ordinary.
const DOUBLES := 2
## Outings that are distributed among the staff. Whatever is listed more often occurs
## more often.
const ERRAND_POOL: Array[StringName] = [
	&"coffee", &"lunch", &"copier", &"toilet", &"meeting", &"window",
	&"lunch", &"toilet", &"meeting", &"window", &"smoke",
]

## 0: different staff every round.
@export var staff_seed: int = 0
@export var employee_count: int = 10
@export var cleaner_count: int = 1
@export var guard_count: int = 1
@export var handyman_count: int = 1
## One person per role, after the usual staff. A new role needs only its data file.
@export var extra_roles: Array[StaffRole] = []
## Off: the level calls spawn() itself.
@export var autostart: bool = true
## Speeds up waiting in the daily routine, for tests.
@export var time_scale: float = 1.0

var profiles: Array[StaffProfile] = []
## The seed this staff was made with, even if staff_seed was 0.
var used_seed: int = 0


func _ready() -> void:
	if autostart:
		# Only when the whole level is ready, so that everyone hears staff_ready.
		spawn.call_deferred()


## Makes the staff and puts everyone in place. Earlier staff disappears.
func spawn() -> Array[StaffProfile]:
	for profile in profiles:
		if is_instance_valid(profile.person):
			profile.person.free()
	for toolbox in get_tree().get_nodes_in_group("toolboxes"):
		toolbox.free()
	used_seed = staff_seed if staff_seed != 0 else randi_range(1, 0x7fffffff)
	var rng := RandomNumberGenerator.new()
	rng.seed = used_seed
	profiles = _make_profiles(rng)
	var deck: Array[StringName] = []
	for profile in profiles:
		_add_person(profile, _errands_for(profile, deck, rng), rng)
	PeopleEvents.staff_ready.emit(profiles)
	return profiles


func _make_profiles(rng: RandomNumberGenerator) -> Array[StaffProfile]:
	var desks: Array[StringName] = []
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		desks.append(spot.name)
	var count := mini(employee_count, desks.size())
	if count < employee_count:
		push_warning("Only %d desks for %d employees" % [desks.size(), employee_count])
	_shuffle(desks, rng)
	var titles := Texts.all(StaffNames.TITLES)
	_shuffle(titles, rng)
	var personalities := _personalities(count, rng)

	var result: Array[StaffProfile] = []
	var looks := Appearance.random_group(rng, Roles.EMPLOYEE.look, count)
	for i in count:
		var profile := StaffProfile.new()
		profile.role = Roles.EMPLOYEE
		profile.title = titles[i % titles.size()]
		profile.personality = personalities[i]
		profile.appearance = looks[i]
		profile.desk = desks[i]
		result.append(profile)
	var cleaners := Appearance.random_group(rng, Roles.CLEANER.look, cleaner_count, looks)
	result.append_array(_service(Roles.CLEANER, cleaners))
	var guards := Appearance.random_group(rng, Roles.GUARD.look, guard_count, looks + cleaners)
	result.append_array(_service(Roles.GUARD, guards))
	# Its own randomness, so that the rest of the staff does not change when he is added.
	var own_rng := RandomNumberGenerator.new()
	own_rng.seed = hash([used_seed, "klusjesman"])
	var handymen := Appearance.random_group(own_rng, Roles.HANDYMAN.look, handyman_count, looks + cleaners + guards)
	result.append_array(_service(Roles.HANDYMAN, handymen))
	var taken := looks + cleaners + guards + handymen
	for role in extra_roles:
		var look := Appearance.random_group(own_rng, role.look, 1, taken)
		taken.append_array(look)
		result.append_array(_service(role, look))
	# Its own randomness too, so that the employees stay the same.
	var character_rng := RandomNumberGenerator.new()
	character_rng.seed = hash([used_seed, "personality"])
	for profile in result.slice(count):
		profile.personality = personality_for(profile.role, character_rng)
	_give_names(result, rng)
	return result


## Profiles for a role without a desk, one per look.
func _service(role: StaffRole, looks: Array[Appearance]) -> Array[StaffProfile]:
	var result: Array[StaffProfile] = []
	for look in looks:
		var profile := StaffProfile.new()
		profile.role = role
		profile.title = Texts.one(role.title) if role.title != "" else Texts.pick(StaffNames.TITLES)
		profile.appearance = look
		result.append(profile)
	return result


## A random personality from those his role allows.
static func personality_for(role: StaffRole, rng: RandomNumberGenerator) -> StaffProfile.Personality:
	var allowed: Array = role.personalities if not role.personalities.is_empty() \
			else StaffProfile.Personality.values()
	return allowed[rng.randi_range(0, allowed.size() - 1)]


## How fast someone with this personality walks.
static func walk_speed_for(personality: StaffProfile.Personality, rng: RandomNumberGenerator) -> float:
	match personality:
		StaffProfile.Personality.COFFEE: return 1.75
		StaffProfile.Personality.SMOKER: return 1.4
		StaffProfile.Personality.PANICKER: return 2.2
	return rng.randf_range(1.5, 1.7)


## First one of everything, then a few doubles, the rest ordinary.
func _personalities(count: int, rng: RandomNumberGenerator) -> Array[StaffProfile.Personality]:
	var extra := SPECIAL.duplicate()
	_shuffle(extra, rng)
	var result := SPECIAL + extra.slice(0, DOUBLES)
	result.resize(count) # fills up with NONE
	_shuffle(result, rng)
	return result


## Unique first name and last name, so that "Bram" is always one person.
func _give_names(staff: Array[StaffProfile], rng: RandomNumberGenerator) -> void:
	var last_names := Texts.all(StaffNames.LAST_NAMES)
	_shuffle(last_names, rng)
	var first_names: Dictionary[StringName, Array] = {}
	for model in StaffNames.FIRST_NAMES:
		first_names[model] = Texts.all(StaffNames.FIRST_NAMES[model])
		_shuffle(first_names[model], rng)
	for profile in staff:
		var first: String = first_names[profile.appearance.model].pop_back()
		profile.display_name = "%s %s" % [first, last_names.pop_back()]


## Fixed outings, from a shared pile so that not everyone does the same.
func _errands_for(profile: StaffProfile, deck: Array[StringName],
		rng: RandomNumberGenerator) -> Array[StringName]:
	if not profile.role.random_errands:
		return profile.role.errands.duplicate()
	var favourite: StringName = Routine.FAVOURITES.get(profile.personality, &"")
	var result: Array[StringName] = []
	var wanted := 3 if favourite == &"" else 2
	while result.size() < wanted:
		var index := deck.find_custom(func(id: StringName) -> bool:
			return id != favourite and not result.has(id))
		if index < 0:
			var fresh := ERRAND_POOL.duplicate()
			_shuffle(fresh, rng)
			deck.append_array(fresh)
		else:
			result.append(deck.pop_at(index))
	return result


func _add_person(profile: StaffProfile, errands: Array[StringName], rng: RandomNumberGenerator) -> void:
	var person: Person = PERSON.instantiate()
	person.name = profile.display_name
	person.display_name = profile.display_name
	person.appearance = profile.appearance
	person.profile = profile
	profile.person = person
	person.walk_speed = walk_speed_for(profile.personality, rng)
	person.add_to_group("staff")
	add_child(person)
	var script := profile.role.routine
	var routine: Routine = script.new() if script != null else Routine.new()
	routine.name = "Routine"
	routine.time_scale = time_scale
	person.add_child(routine)
	routine.plan(errands)
	routine.start_at_base(rng.randf_range(0.1, 1.0))


## Array.shuffle uses the global random generator, and that cannot be repeated.
func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[other]
		list[other] = kept
