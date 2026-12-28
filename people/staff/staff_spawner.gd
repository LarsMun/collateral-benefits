class_name StaffSpawner
extends Node3D
## Verdeelt bij het begin van een ronde het personeel over de verdieping en
## stuurt dan Events.staff_ready. Dezelfde seed geeft hetzelfde personeel.

const PERSON := preload("res://people/person.tscn")
const SPECIAL: Array[StaffProfile.Personality] = [
	StaffProfile.Personality.COFFEE,
	StaffProfile.Personality.SMOKER,
	StaffProfile.Personality.TALKER,
	StaffProfile.Personality.PANICKER,
]
## Zoveel persoonlijkheden komen dubbel voor. De rest is gewoon.
const DOUBLES := 2
## Uitstapjes die onder het personeel worden verdeeld. Wat er vaker staat, komt
## vaker voor.
const ERRAND_POOL: Array[StringName] = [
	&"coffee", &"lunch", &"copier", &"toilet", &"meeting", &"window",
	&"lunch", &"toilet", &"meeting", &"window", &"smoke",
]

## 0: elke ronde ander personeel.
@export var staff_seed: int = 0
@export var employee_count: int = 10
@export var cleaner_count: int = 1
@export var guard_count: int = 1
@export var handyman_count: int = 1
## Uit: het level roept zelf spawn() aan.
@export var autostart: bool = true
## Versnelt het wachten in het dagritme, voor tests.
@export var time_scale: float = 1.0

var profiles: Array[StaffProfile] = []
## De seed waarmee dit personeel gemaakt is, ook als staff_seed 0 was.
var used_seed: int = 0


func _ready() -> void:
	if autostart:
		# Pas als het hele level klaarstaat, zodat iedereen staff_ready hoort.
		spawn.call_deferred()


## Maakt het personeel en zet iedereen op zijn plek. Eerder personeel verdwijnt.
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
	Events.staff_ready.emit(profiles)
	return profiles


func _make_profiles(rng: RandomNumberGenerator) -> Array[StaffProfile]:
	var desks: Array[StringName] = []
	for spot in Spot.of_kind(get_tree(), Spot.Kind.DESK):
		desks.append(spot.name)
	var count := mini(employee_count, desks.size())
	if count < employee_count:
		push_warning("Maar %d bureaus voor %d medewerkers" % [desks.size(), employee_count])
	_shuffle(desks, rng)
	var titles := Texts.all(StaffNames.TITLES)
	_shuffle(titles, rng)
	var personalities := _personalities(count, rng)

	var result: Array[StaffProfile] = []
	var looks := Appearance.random_group(rng, Appearance.Role.OFFICE, count)
	for i in count:
		var profile := StaffProfile.new()
		profile.title = titles[i % titles.size()]
		profile.personality = personalities[i]
		profile.appearance = looks[i]
		profile.desk = desks[i]
		result.append(profile)
	var cleaners := Appearance.random_group(rng, Appearance.Role.CLEANER, cleaner_count, looks)
	result.append_array(_service(StaffProfile.Job.CLEANER, StaffNames.CLEANER_TITLE, cleaners))
	var guards := Appearance.random_group(rng, Appearance.Role.GUARD, guard_count, looks + cleaners)
	result.append_array(_service(StaffProfile.Job.GUARD, StaffNames.GUARD_TITLE, guards))
	# Eigen toeval, zodat de rest van het personeel niet verandert als hij erbij komt.
	var own_rng := RandomNumberGenerator.new()
	own_rng.seed = hash([used_seed, "klusjesman"])
	var handymen := Appearance.random_group(own_rng, Appearance.Role.HANDYMAN, handyman_count, looks + cleaners + guards)
	result.append_array(_service(StaffProfile.Job.HANDYMAN, StaffNames.HANDYMAN_TITLE, handymen))
	_give_names(result, rng)
	return result


func _service(job: StaffProfile.Job, title: String, looks: Array[Appearance]) -> Array[StaffProfile]:
	var result: Array[StaffProfile] = []
	for look in looks:
		var profile := StaffProfile.new()
		profile.job = job
		profile.title = Texts.one(title)
		profile.appearance = look
		result.append(profile)
	return result


## Eerst van alles één, dan een paar dubbele, de rest gewoon.
func _personalities(count: int, rng: RandomNumberGenerator) -> Array[StaffProfile.Personality]:
	var extra := SPECIAL.duplicate()
	_shuffle(extra, rng)
	var result := SPECIAL + extra.slice(0, DOUBLES)
	result.resize(count) # vult aan met NONE
	_shuffle(result, rng)
	return result


## Unieke voornaam en achternaam, zodat "Bram" altijd één persoon is.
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


## Vaste uitstapjes, van een gedeelde stapel zodat niet iedereen hetzelfde doet.
func _errands_for(profile: StaffProfile, deck: Array[StringName],
		rng: RandomNumberGenerator) -> Array[StringName]:
	match profile.job:
		StaffProfile.Job.CLEANER: return [&"window", &"lunch"]
		StaffProfile.Job.HANDYMAN: return [] # hij heeft zijn eigen ronde
		StaffProfile.Job.GUARD: return [Routine.PATROL, &"toilet", &"window"]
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
	match profile.personality:
		StaffProfile.Personality.COFFEE: person.walk_speed = 1.75
		StaffProfile.Personality.SMOKER: person.walk_speed = 1.4
		StaffProfile.Personality.PANICKER: person.walk_speed = 2.2
		_: person.walk_speed = rng.randf_range(1.5, 1.7)
	person.add_to_group("staff")
	add_child(person)
	var routine: Routine = HandymanRoutine.new() if profile.job == StaffProfile.Job.HANDYMAN else Routine.new()
	routine.name = "Routine"
	routine.time_scale = time_scale
	person.add_child(routine)
	routine.plan(errands)
	routine.start_at_base(rng.randf_range(0.1, 1.0))


## Array.shuffle gebruikt de algemene toevalsgenerator, en die is niet te herhalen.
func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[other]
		list[other] = kept
