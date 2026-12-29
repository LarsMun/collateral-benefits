extends TestCase
## Wat het personeel terugdoet: reacties op geweld, worpen, de bewaker met zijn
## stok, versterking, bloed en zenuwen.

const PERSON := preload("res://people/person.tscn")
const CONSULTANT := preload("res://people/consultant.tscn")
const LEVEL := preload("res://office/play_office.tscn")

var _player: Consultant
var _raised: int = 0


func _ready() -> void:
	Events.alarm_raised.connect(func(_p: Person) -> void: _raised += 1)


# --- Hulpjes ---

func _setup(player_at := Vector3.ZERO) -> void:
	_raised = 0
	add_floor(80.0)
	var region := NavigationRegion3D.new()
	var routes := NavigationMesh.new()
	routes.vertices = PackedVector3Array([Vector3(-39, 0.5, -39), Vector3(39, 0.5, -39),
			Vector3(39, 0.5, 39), Vector3(-39, 0.5, 39)])
	routes.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = routes
	stage.add_child(region)
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	NavigationServer3D.map_set_use_async_iterations(region.get_navigation_map(), false)
	_player = CONSULTANT.instantiate()
	_player.position = player_at
	stage.add_child(_player)
	_player.set_physics_process(false)
	await steps(5)


## Iemand die naar de speler kijkt.
func _person(at: Vector3, job := StaffProfile.Job.EMPLOYEE,
		personality := StaffProfile.Personality.NONE) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	var offset := _player.position - at
	person.rotation.y = atan2(-offset.x, -offset.z)
	person.profile = StaffProfile.new()
	person.profile.job = job
	person.profile.personality = personality
	stage.add_child(person)
	Watcher.attach_to(person)
	Fighter.attach_to(person)
	return person


func _stab(victim: Person, damage: float = 20.0) -> void:
	victim.receive_blow(Blow.make(_player, &"pencil", victim.global_position + Vector3.UP * 1.3,
			victim.global_position - _player.global_position, damage))


func _spot(kind: Spot.Kind, at: Vector3) -> void:
	var spot := Spot.new()
	spot.kind = kind
	spot.position = at
	stage.add_child(spot)


## Zet de reactie vast, los van het toeval.
func _force(person: Person, reaction: Fighter.Reaction, turns: int = 1) -> void:
	var fighter := Fighter.of(person)
	person.take_control(fighter, Fighter.PRIORITY)
	fighter._react(reaction)
	fighter._turns_left = turns


# --- Reacties ---

func test_elke_reactie_komt_voor() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 4))
	var worrier := _person(Vector3(2, 0, 4), StaffProfile.Job.EMPLOYEE, StaffProfile.Personality.PANICKER)
	var seen := {}
	var fled := 0
	for i in 60:
		seed(i)
		seen[Fighter.of(person).choose()] = true
		if Fighter.of(worrier).choose() == Fighter.Reaction.FLEE:
			fled += 1
	check_equal(seen.size(), 5, "vijf verschillende reacties")
	check(fled > 45, "de paniekzaaier vlucht bijna altijd (%d van 60)" % fled)


func test_wie_een_klap_overleeft_wankelt_en_reageert() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 1.2))
	await steps(3)
	_stab(person)
	check(person.is_staggering(), "even uit zijn doen")
	check(person.controller == person, "niemand anders bestuurt hem")
	check(await until(func() -> bool: return not person.is_staggering(), 1.0), "dat duurt kort")
	check(await until(func() -> bool:
		return Fighter.of(person).state > Fighter.State.SHOCKED or Watcher.of(person)._is_busy(), 3.0), "en doet dan iets")


func test_alleen_wie_het_ziet_reageert() -> void:
	await _setup()
	var victim := _person(Vector3(0, 0, 1.2))
	var near := _person(Vector3(0, 0, 5))
	var turned := _person(Vector3(0, 0, -6))
	turned.rotation.y += PI
	await steps(3)
	_stab(victim)
	check(Fighter.of(near).is_active(), "ziet het gebeuren")
	check(not Fighter.of(turned).is_active(), "staat met zijn rug ernaartoe")


func test_dood_door_een_klap() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 1.2))
	_stab(person, 200.0)
	check(person.health.is_dead and person.was_attacked(), "dood door een aanval")
	await steps(30)
	check(not Fighter.of(person).is_active(), "doden vechten niet")


func test_nooit_een_zwerm() -> void:
	for round_seed: int in [1, 2, 3]:
		seed(round_seed)
		await _setup()
		var people: Array[Person] = []
		for i in 9:
			people.append(_person(Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 9.0) * (3.0 + i % 3)))
			Fighter.of(people[i]).nerve = 5.0
		for i in 2:
			_person(Vector3(8 + i, 0, 8), StaffProfile.Job.GUARD)
		await steps(3)
		_player.health.max_health = 1e6
		_player.health.current = 1e6
		var most := {Fighter.CLOSE: 0, Fighter.THROWERS: 0}
		for i in 20 * 60:
			if i % 240 == 0:
				for person in people:
					Fighter.of(person).see_blow(person, Blow.make(_player, &"pencil", Vector3.ZERO, Vector3.FORWARD))
			for role: StringName in most:
				most[role] = maxi(most[role], get_tree().get_nodes_in_group(role).size())
			var striking := get_tree().get_nodes_in_group("people").filter(func(person: Person) -> bool:
				var duty := Watcher.of(person) as GuardDuty
				return Fighter.of(person).state == Fighter.State.STRIKE or duty != null and duty.state == GuardDuty.State.STRIKE)
			if striking.size() > 2:
				check(false, "%d slaan tegelijk" % striking.size())
				break
			await get_tree().physics_frame
		check_equal(most[Fighter.CLOSE], 2, "twee dichtbij, seed %d" % round_seed)
		check_equal(most[Fighter.THROWERS], 2, "twee werpers, seed %d" % round_seed)
		check(_player.health.current < 1e6, "en ze raken hem")
		for child in stage.get_children():
			child.free()


# --- Gooien ---

func test_worp_raakt_wie_stilstaat_en_mist_wie_opzij_gaat() -> void:
	await _setup()
	var hits := {false: 0, true: 0}
	for steps_aside: bool in [false, true]:
		for i in 12:
			seed(i)
			_player.global_position = Vector3.ZERO
			_player.health.current = 100.0
			var item := ThrownItem.make(stage, (i % 6) as ThrownItem.Kind, Vector3(0.3, 1.6, 3.2 + 0.4 * i))
			item.throw_at(Vector3.UP * Fighter.CHEST, stage)
			for j in 70:
				if steps_aside:
					_player.global_position.x += 1.8 / 60.0
				await get_tree().physics_frame
			hits[steps_aside] += 1 if _player.health.current < 100.0 else 0
			check(is_instance_valid(item) and not item.is_flying, "ligt daarna gewoon op de grond")
	check(hits[false] >= 10, "stilstaan is raak (%d van 12)" % hits[false])
	check(hits[true] <= 2, "opzij is mis (%d van 12)" % hits[true])


func test_gooiende_collega() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 5))
	seed(5)
	_force(person, Fighter.Reaction.THROW)
	check(await until(func() -> bool: return Fighter.of(person).state == Fighter.State.AIM, 4.0), "neemt een aanloop")
	var since := Engine.get_physics_frames()
	check(Fighter.of(person).item != null, "met iets in zijn hand")
	check(await until(func() -> bool: return Fighter.of(person).state == Fighter.State.RECOVER, 2.0), "gooit")
	var wind_up := (Engine.get_physics_frames() - since) / 60.0
	check(wind_up > 0.45 and wind_up < 0.9, "aanloop was %.2f s" % wind_up)
	check(await until(func() -> bool: return _player.health.current < 100.0, 2.0), "raak")
	check_equal(_player.health.last_cause, &"thrown", "oorzaak")
	await steps(120)
	var item: ThrownItem = get_tree().get_first_node_in_group(ThrownItem.GROUP)
	check(item.global_position.y < 0.5 and item.holder == null, "ligt op de grond")
	item.hold_by(person)
	await steps(3)
	check(item.global_position.y > 0.6, "en kan weer opgepakt worden")


## Zoals de speler terugkaatst: hij wordt zelf de afzender van de klap.
func test_teruggeslagen_worp_raakt_een_collega() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 4))
	person.receive_blow(Blow.make(_player, &"thrown", person.global_position + Vector3.UP, Vector3.BACK))
	check_equal(person.health.current, 66.0, "raakt de werper")
	check(Fighter.of(person).is_active(), "en die is daar niet blij mee")


# --- Slaan ---

func test_collega_slaat_van_dichtbij() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 3))
	_force(person, Fighter.Reaction.HIT)
	check(await until(func() -> bool: return _player.health.current < 100.0, 6.0), "raak")
	check_equal(_player.health.last_cause, &"fist", "oorzaak")
	check_equal(_player.health.current, 66.0, "een gewone klap")


func _heavy_swing(steps_aside: bool) -> Person:
	await _setup()
	var guard := _person(Vector3(0, 0, 1.1), StaffProfile.Job.GUARD)
	var duty := Watcher.of(guard) as GuardDuty
	duty._until_heavy = 0
	duty.send_to(_player.global_position)
	check(await until(func() -> bool: return duty.is_winding_up_heavy(), 3.0), "haalt ver uit")
	var since := Engine.get_physics_frames()
	while duty.is_winding_up_heavy():
		if steps_aside and Engine.get_physics_frames() - since > 24:
			_player.global_position.x += 1.8 / 60.0
		await get_tree().physics_frame
	var wind_up := (Engine.get_physics_frames() - since) / 60.0
	check(wind_up > 0.7 and wind_up < 1.0, "aanloop was %.2f s" % wind_up)
	return guard


func test_zware_klap_is_dodelijk() -> void:
	var _guard := await _heavy_swing(false)
	check(_player.health.is_dead, "in één keer")
	check_equal(_player.health.last_cause, &"baton", "door de stok")


func test_zware_klap_is_te_ontwijken() -> void:
	var guard := await _heavy_swing(true)
	check(not _player.health.is_dead, "opzij is mis")
	check(guard.is_off_balance, "hij is uit balans")
	_stab(guard, 34.0)
	check_equal(guard.health.current, GuardDuty.HEALTH - 68.0, "dat komt dubbel aan")
	await steps(90)
	check(not guard.is_off_balance, "en herstelt")
	check((Watcher.of(guard) as GuardDuty).is_active(), "hij geeft niet op")


func test_bewaker_heeft_vier_steken_nodig() -> void:
	await _setup()
	var guard := _person(Vector3(0, 0, 1.1), StaffProfile.Job.GUARD)
	for i in 4:
		check(not guard.health.is_dead, "leeft nog na %d" % i)
		guard.is_off_balance = false
		_stab(guard, 55.0)
		if i == 0:
			await steps(40)
			check_equal(_raised, 1, "hij slaat alarm")
			check((Watcher.of(guard) as GuardDuty).is_active(), "en vecht terug")
	check(guard.health.is_dead, "vier is genoeg")


func test_wie_een_aanval_ziet_vecht_en_meldt_niet_alleen() -> void:
	await _setup()
	var person := _person(Vector3(0, 0, 4))
	var guard := _person(Vector3(3, 0, 4), StaffProfile.Job.GUARD)
	await steps(3)
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(Fighter.of(person).is_active(), "de collega kiest wat hij doet")
	check((Watcher.of(guard) as GuardDuty).is_active(), "de bewaker komt")


func test_bewaker_slaat_en_houdt_op_als_het_klaar_is() -> void:
	seed(2)
	await _setup()
	var guard := _person(Vector3(0, 0, 9), StaffProfile.Job.GUARD)
	Events.alarm_raised.emit(null)
	check(await until(func() -> bool: return _player.health.is_dead, 25.0), "de speler gaat neer")
	check(await until(func() -> bool: return guard.controller == null, 3.0), "bewaker weer vrij")
	check_equal(guard.walk_speed, 1.6, "op gewone snelheid")


# --- Bloed en zenuwen ---

func test_bloed_wordt_gevonden_gemeld_en_opgeruimd() -> void:
	seed(3)
	await _setup(Vector3(-20, 0, -20))
	var nerves := Nerves.new()
	stage.add_child(nerves)
	_spot(Spot.Kind.GUARD, Vector3(10, 0, 0))
	for i in 3:
		Stain.add(stage, Vector3(0, 0, 3 + i * 1.5), 0.6).add_child(MeshInstance3D.new())
	var finder := _person(Vector3(0, 0, 0))
	finder.rotation.y = PI
	check(await until(func() -> bool: return Watcher.of(finder)._blood != null, 2.0), "schrikt")
	check(nerves.value > 0.3, "de spanning stijgt")
	var cleaner := _person(Vector3(-6, 0, 0), StaffProfile.Job.CLEANER)
	BloodDuty.attach_to(cleaner)
	# Af en toe haalt iemand zijn schouders op; dan vindt hij straks nieuw bloed.
	var extra := 0
	while extra < 4:
		await until(func() -> bool: return _raised > 0 or finder.controller == null, 40.0)
		if _raised > 0:
			break
		extra += 1
		Stain.add(stage, finder.global_position - finder.global_basis.z * 2.0, 0.6)
		await steps(60)
	check(_raised > 0, "bewaking gebeld")
	check(await until(func() -> bool:
		return not get_tree().get_nodes_in_group("stains").any(func(stain: Stain) -> bool: return stain.has_meta(&"found")),
		60.0), "al het gevonden bloed is weg")
	check(get_tree().get_nodes_in_group("stains").size() <= extra, "hooguit nog wat niemand zag")
	check(await until(func() -> bool: return cleaner.controller == null, 5.0), "schoonmaker weer vrij")


func test_blood_from_an_accident_is_not_suspicious() -> void:
	await _setup(Vector3(-20, 0, -20))
	Stain.add(stage, Vector3(0, 0, 3), 0.6, false)
	var person := _person(Vector3(0, 0, 0))
	person.rotation.y = PI
	await steps(90)
	check(person.controller == null, "hij haalt zijn schouders op")


func test_zenuwen_stijgen_en_dalen() -> void:
	await _setup()
	var nerves := Nerves.new()
	stage.add_child(nerves)
	for i in 9:
		Nerves.raise(get_tree(), 0.25, Nerves.ACCIDENT_LIMIT)
	await steps(2)
	check_equal(nerves.level(), 1, "gewone ongevallen: hooguit 1")
	Nerves.raise(get_tree(), 1.0)
	await steps(2)
	check_equal(nerves.level(), 2, "een moord erbij")
	Nerves.raise(get_tree(), 5.0)
	await steps(2)
	check_equal(nerves.level(), 3, "paniek")
	check(nerves.value <= 3.0, "niet meer dan 3")
	nerves.value = 2.0
	await steps(2)
	check_equal(nerves.level(), 2, "zakt weer")
	await steps(60)
	check(nerves.value < 2.0 and nerves.value > 1.9, "maar langzaam")


# --- Op de verdieping ---

func _start(staff_seed: int) -> OfficeRound:
	_raised = 0
	var level: Node3D = LEVEL.instantiate()
	without_cutaway(level)
	(level.get_node("Staff") as StaffSpawner).staff_seed = staff_seed
	(level.get_node("Assignment") as Assignment).random_seed = staff_seed
	stage.add_child(level)
	var office_round: OfficeRound = level.get_node("Round")
	await until(func() -> bool: return office_round.assignment.dossier != null, 10.0)
	_player = level.get_node("Floor/Player")
	pocket_pencil(_player)
	await until(func() -> bool:
		return not NavigationServer3D.map_get_path(level.get_world_3d().navigation_map,
				Vector3(-16, 0, -7), Vector3(17, 0, 4), true).is_empty(), 10.0)
	return office_round


func test_versterking_komt_en_is_begrensd() -> void:
	var office_round := await _start(4)
	var backup: Reinforcements = office_round.get_node("Reinforcements")
	_player.health.max_health = 1e6
	_player.health.current = 1e6
	for i in 4:
		for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
			duty.send_to(_player.global_position)
		Events.alarm_raised.emit(null)
		if i == 0:
			check(backup.is_coming(), "onderweg")
			await steps(19 * 60)
			check_equal(backup.guards().size(), 1, "nog niet")
		# Het alarm loopt door zolang ze hem zien.
		for j in 13 * 60 if i == 0 else 31 * 60:
			if j % 120 == 0:
				for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
					if not duty.is_active():
						duty.send_to(_player.global_position)
			await get_tree().physics_frame
		check_equal(backup.guards().size(), mini(2 + i, 3), "bewakers na alarm %d" % (i + 1))
	check_equal(get_tree().get_nodes_in_group("staff").size(), 13, "ze tellen niet als personeel")


func test_dood_door_de_bewaker_op_het_formulier() -> void:
	var office_round := await _start(4)
	_player.receive_blow(Blow.make(null, &"baton", Vector3.ZERO, Vector3.FORWARD, 100.0))
	check(office_round.is_over, "ronde voorbij")
	var body: String = office_round.get_parent().get_node("Hud")._end_body.text
	check(Texts.all("END_BEATEN").any(func(line: String) -> bool: return body.contains(line)), "eigen tekst: " + body)
	for cause: StringName in [&"fist", &"baton"]:
		check(OfficeRound.method(cause) != Texts.one("METHOD_UNKNOWN"), "methode %s" % cause)


## Twee keer een bloedbad van een paar tellen, en dan drie minuten kijken.
func test_niemand_loopt_vast() -> void:
	for staff_seed: int in [7, 21]:
		seed(staff_seed)
		var office_round := await _start(staff_seed)
		var nerves := Nerves.in_tree(get_tree())
		_player.health.max_health = 1e6
		_player.health.current = 1e6
		_player.set_physics_process(false)
		_player.global_position = Vector3(-8, 0, -10.6)
		var staff := get_tree().get_nodes_in_group("staff")
		var reactions := {}
		for i in 5:
			await steps(150)
			var victims := staff.filter(func(person: Person) -> bool:
				# Valt het doelwit, dan is de ronde gewonnen en vecht niemand meer.
				return not person.is_helpless() and person != office_round.assignment.dossier.target.person \
						and Watcher.of(person)._in_same_room(_player))
			if victims.is_empty():
				continue
			var victim: Person = victims.pick_random()
			_stab(victim, 200.0 if i % 2 == 0 else 20.0)
			Stain.add(office_round.get_parent(), victim.global_position, 0.5)
			for person: Person in staff:
				if Fighter.of(person).is_active():
					reactions[Fighter.of(person).reaction] = true
		check(nerves.value > 0.5, "zenuwen gestegen")
		check(reactions.size() >= 2, "verschillende reacties, kreeg %s" % [reactions.keys()])
		_player.global_position = Vector3(-17, 0, 2) # rookbalkon
		_player.is_untouchable = true
		var last := {}
		var still := {}
		for second in 180:
			await steps(60)
			for person: Person in staff:
				if person.is_helpless():
					continue
				var moved: bool = person.global_position.distance_to(last.get(person, Vector3.INF)) > 0.2
				last[person] = person.global_position
				# Stilstaan mag, behalve als hij hoort te lopen of nog vecht.
				var stuck: bool = not moved and (person.is_walking or Fighter.of(person).is_active())
				still[person] = still.get(person, 0) + 1 if stuck else 0
				if still[person] == 12:
					check(false, "%s staat vast (seed %d, na %d s): %s bij %s" % [person.display_name, staff_seed,
							second, person.controller, person.global_position])
		for person: Person in staff:
			if not person.is_helpless():
				check(not Fighter.of(person).is_active(), "niemand vecht nog")
				check(person.controller != null, "%s doet weer iets" % person.display_name)
		check(not GuardDuty.any_active(get_tree()), "bewaking weer rustig")
		check(get_tree().get_nodes_in_group(Fighter.CLOSE).is_empty(), "geen plaatsen bezet")
		stage.get_child(0).free()
		await steps(3)


# --- Wie weet wie het deed? ---

## Een lichaam ver bij de speler vandaan, en een bewaker die het vindt.
func _found_body() -> Person:
	await _setup(Vector3(0, 0, -6))
	var body := _person(Vector3(0, 0, 6))
	await steps(2)
	_stab(body, 200.0)
	var guard := _person(Vector3(4, 0, 6), StaffProfile.Job.GUARD)
	guard.rotation.y = PI / 2.0
	check(await until(func() -> bool: return Watcher.of(guard)._is_busy(), 4.0), "hij vindt het lichaam")
	return guard


func test_wie_een_lichaam_vindt_kent_de_dader_niet() -> void:
	var guard: Person = await _found_body()
	var duty := Watcher.of(guard) as GuardDuty
	check(not duty.knows_culprit, "weet het niet")
	_player.global_position = guard.global_position - guard.global_basis.z * 3.0
	for i in 180:
		await steps(1)
		check(duty.state != GuardDuty.State.CHASE, "laat de speler met rust")
		if duty.state == GuardDuty.State.CHASE:
			return
	check(await until(func() -> bool: return not duty.is_active(), 20.0), "en geeft het zoeken op")


func test_wie_dan_een_klap_ziet_weet_het_wel() -> void:
	var guard: Person = await _found_body()
	var duty := Watcher.of(guard) as GuardDuty
	_player.global_position = guard.global_position - guard.global_basis.z * 3.0
	var attack := KnockOut.new()
	Events.sabotage_performed.emit(attack, _player)
	attack.free()
	check(duty.knows_culprit and duty.state == GuardDuty.State.CHASE, "betrapt")


func test_versterking_weet_niet_meer_dan_de_rest() -> void:
	var office_round := await _start(4)
	var backup: Reinforcements = office_round.get_node("Reinforcements")
	var finder: Person = get_tree().get_nodes_in_group("staff")[0]
	var watcher := Watcher.of(finder)
	watcher.seen_at = Vector3(5, 0, 10)
	watcher.knows_culprit = false
	Events.alarm_raised.emit(finder)
	await steps(5)
	check(not backup._knows, "geen signalement")
	check(backup._last_seen.distance_to(_player.global_position) > 3.0, "en niet waar de speler is")
	backup._send()
	for duty: GuardDuty in get_tree().get_nodes_in_group("guard_duties"):
		check(not duty.knows_culprit, "bewaker zoekt alleen")


func test_er_liggen_wapens_klaar() -> void:
	await _start(4)
	await steps(5)
	var kinds := get_tree().get_nodes_in_group(ThrownItem.GROUP).map(func(item: ThrownItem) -> int: return item.kind)
	check(ThrownItem.Kind.CAKE_KNIFE in kinds and ThrownItem.Kind.SCREWDRIVER in kinds, "mes en schroevendraaier")
	check(kinds.size() >= 6, "genoeg te vinden: %d" % kinds.size())
	for item: ThrownItem in get_tree().get_nodes_in_group(ThrownItem.GROUP):
		print("ligt ", ThrownItem.Kind.keys()[item.kind], " ", item.global_position.snapped(Vector3.ONE * 0.01))


## De speler blijft mikken. Niemand mag daar eindeloos op blijven hangen; wie
## het niet meer ziet, mag rustig staan.
func test_blijven_mikken_zet_niemand_vast() -> void:
	for round_seed: int in [1, 2, 3, 4]:
		seed(round_seed)
		for child in stage.get_children():
			child.free()
		await _setup()
		_player.health.max_health = 1e6
		_player.health.current = 1e6
		var people: Array[Person] = []
		for i in 4:
			people.append(_person(Vector3.BACK.rotated(Vector3.UP, i * 0.5 - 0.75) * 5.0))
		await steps(3)
		var threat := Assault.new()
		stage.add_child(threat)
		threat.tool = &"thrown"
		Events.sabotage_started.emit(threat, _player)
		await steps(60)
		var still := {}
		var worst := 0
		var resets := 0
		for i in 40 * 60:
			await steps(1)
			for person in people:
				var watcher := Watcher.of(person)
				if Fighter.of(person).is_active() and watcher.suspicion > 0.0:
					resets += 1
				var is_idle := not person.is_walking and Fighter.of(person).state in [Fighter.State.CALM, Fighter.State.SHOCKED, Fighter.State.KEEP_AWAY] \
						and not watcher._is_busy() and watcher.sees_threat()
				still[person] = still.get(person, 0) + 1 if is_idle else 0
				worst = maxi(worst, still[person])
		check_equal(resets, 0, "het teken loopt niet steeds opnieuw vol")
		check(worst < 5 * 60, "niemand staat er lang niets te doen: %.1f s" % (worst / 60.0))
		Events.sabotage_stopped.emit(threat, _player)
		check(await until(func() -> bool: return people.all(func(person: Person) -> bool:
			return not Fighter.of(person).is_active()), 45.0), "en daarna kalmeert iedereen")
