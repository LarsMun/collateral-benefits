extends TestCase
## Vallende lichamen, raakreacties, afwerkingen en bloed.

const PERSON := preload("res://people/person.tscn")
const FLOOR := preload("res://office/office_floor.tscn")
const BONES: Array[String] = ["Head", "Chest", "Hips", "LowerArm.L", "LowerArm.R", "Wrist.L", "Wrist.R",
	"LowerLeg.L", "LowerLeg.R", "Foot.L", "Foot.R"]

var _rng := RandomNumberGenerator.new()


func _person(at: Vector3, angle: float = 0.0) -> Person:
	var person: Person = PERSON.instantiate()
	person.position = at
	person.rotation.y = angle
	stage.add_child(person)
	PersonActions.attach_to(person)
	return person


func _wall(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = center
	body.add_child(collision)
	stage.add_child(body)


## Zoals person.gd het hoort te doen.
func _follow_body(person: Person) -> void:
	person.look.settled.connect(func(place: Vector3, angle: float) -> void:
		person.global_position = place
		person.rotation.y = angle
		person.reset_physics_interpolation())


func _kill(person: Person, push: Vector3) -> void:
	var blow := Blow.make(null, &"pencil", person.global_position + Vector3.UP * 1.2, push, INF)
	blow.force = push.length()
	person.receive_blow(blow)


func _bones(look: CharacterLook) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for bone in BONES:
		result.append(look.bone_position(bone))
	return result


func _rest(look: CharacterLook) -> bool:
	return await until(func() -> bool: return not look.is_falling(), 9.0)


# --- Vallen ---

func test_dertig_duwen_in_kantoortuin_en_kantine() -> void:
	seed(7)
	_rng.seed = 7
	var level := FLOOR.instantiate()
	stage.add_child(level)
	await steps(5)
	for room_name: String in ["Kantoortuin", "Kantine"]:
		var room: Node3D = level.get_node("Rooms/" + room_name)
		var size: Vector2 = (room as OfficeRoom).size
		for round_ in 3:
			var people: Array[Person] = []
			var fastest := 0.0
			var steady := 0.0
			var crossed := 0
			while people.size() < 5:
				var at := room.global_position + Vector3(_rng.randf_range(-0.5, 0.5) * (size.x - 1.2), 0.05, _rng.randf_range(-0.5, 0.5) * (size.y - 1.2))
				if _is_open(at):
					people.append(_person(at, _rng.randf() * TAU))
			await steps(3)
			var last: Array = []
			for person in people:
				_kill(person, Vector3(2.0 + _rng.randf() * 2.5, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU))
				last.append(_bones(person.look))
			check(Ragdoll.active_count() <= Ragdoll.MAX_ACTIVE, "hoogstens vijf")
			for i in 420:
				await steps(1)
				for j in people.size():
					var now := _bones(people[j].look)
					for k in 3: # hoofd, borst, heupen; een hand die losschiet mag
						fastest = maxf(fastest, now[k].distance_to(last[j][k]) * 60.0)
					steady = maxf(steady, now[2].distance_to(last[j][2]) * 60.0)
					crossed += int(not _is_clear(last[j][2], now[2]))
					last[j] = now
			check_equal(crossed, 0, "%s: niemand gaat door een muur" % room_name)
			check(steady < Ragdoll.MAX_SPEED + 1.5, "%s: de romp schiet niet weg (%.1f m/s)" % [room_name, steady])
			check(fastest < 14.0, "%s: niets schiet weg (%.1f m/s)" % [room_name, fastest])
			for person in people:
				check(not person.look.is_falling(), "%s: ligt stil" % room_name)
				for i in BONES.size():
					var bone := person.look.bone_position(BONES[i])
					check(bone.y > -0.03, "%s: %s zakt door de vloer: %.3f" % [room_name, BONES[i], bone.y])
					check(room.contains(bone) or not _is_solid(bone), "%s: %s in of door een muur: %s" % [room_name, BONES[i], room.to_local(bone)])
				person.queue_free()
			await steps(2)


## Wie door een open deur valt, ligt buiten de ruimte maar is nergens door een muur
## gegaan: de heupen niet onderweg, en niets steekt nu nog in een muur.
func _is_solid(point: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = point + Vector3.UP * 0.1
	query.collision_mask = 1
	return not stage.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func _is_clear(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.1, to + Vector3.UP * 0.1, 1)
	return stage.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _is_open(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = 1.5
	query.shape = shape
	query.transform.origin = at + Vector3.UP * 0.9
	query.collision_mask = 5 | 8
	return stage.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func test_houding_blijft_en_verspringt_niet() -> void:
	add_floor()
	var person := _person(Vector3.ZERO)
	var log_: Array = []
	# Person verhuist zelf bij settled, dus de houding meten we vlak ervoor.
	var before: Array = []
	person.look.settled.connect(func(place: Vector3, angle: float) -> void:
		log_.append([place, angle, before.duplicate()]))
	await steps(10)
	_kill(person, Vector3(1.5, 0, 2.5))
	check(person.look.is_limp, "slap")
	for i in 900:
		if not person.look.is_falling():
			break
		before.assign(_bones(person.look))
		await steps(1)
	check(not person.look.is_falling(), "komt tot rust")
	check_equal(log_.size(), 1, "een keer settled")
	check(person.global_position.distance_to(log_[0][0]) < 0.001, "de persoon is mee")
	var now := _bones(person.look)
	for i in now.size():
		check(now[i].distance_to(log_[0][2][i]) < 0.02, "%s verspringt %.3f m" % [BONES[i], now[i].distance_to(log_[0][2][i])])
	check(person.look.find_children("*", "RigidBody3D", true, false).filter(
			func(body: Node) -> bool: return not body.is_queued_for_deletion()).is_empty(), "lichamen opgeruimd")
	await steps(60)
	var later := _bones(person.look)
	for i in now.size():
		check(later[i].distance_to(now[i]) < 0.001, "%s blijft liggen" % BONES[i])
	check(person.look.is_limp, "nog steeds slap")


func test_persoon_komt_onder_de_houding_dead() -> void:
	add_floor()
	for i in 4:
		var person := _person(Vector3(i * 3.0 - 5.0, 0, 0), i * 1.3)
		_follow_body(person)
		await steps(5)
		_kill(person, Vector3(0, 0, 3.0).rotated(Vector3.UP, i * 2.0))
		await _rest(person.look)
		var head := person.to_local(person.look.bone_position("Head"))
		check(head.z > 0.5 and absf(head.x) < 0.7, "hoofd ligt achter hem: %s" % head)
		await steps(30)
		var actions := PersonActions.of(person)
		check(actions.is_down() and actions.has_settled(), "uitgeschakeld en stil")
		check(Reach.flat_distance(actions.frisk.global_position, person.look.body_position()) < 0.6, "fouilleren bij het lichaam")


func test_wie_beweegt_valt_door() -> void:
	add_floor()
	var ends: Array[float] = []
	for speed: float in [0.0, 3.0]:
		var person := _person(Vector3(speed, 0, 0))
		await steps(5)
		person.set_physics_process(false) # zoals bij wie dood is
		person.velocity = Vector3(0, 0, -speed)
		person.look.go_limp(Vector3.ZERO, person.global_position + Vector3.UP)
		await _rest(person.look)
		check(person.look.body_position().y < 0.45, "ligt op de vloer: %.2f" % person.look.body_position().y)
		ends.append(person.look.body_position().z)
	check(ends[1] < ends[0] - 0.4, "de loper komt verder: %s" % [ends])


func test_blijft_voor_de_muur() -> void:
	add_floor()
	_wall(Vector3(0, 1.5, 1.0), Vector3(12, 3, 0.25))
	for i in 5:
		var person := _person(Vector3(i * 2.0 - 4.0, 0, 0.45), i * 0.9)
		await steps(2)
		_kill(person, Vector3(0, 0, 4.0))
	await steps(400)
	for look: CharacterLook in stage.find_children("*", "CharacterLook", true, false):
		for bone in BONES:
			check(look.bone_position(bone).z < 0.93, "%s in de muur: %.2f" % [bone, look.bone_position(bone).z])


func test_hoogstens_vijf_tegelijk() -> void:
	add_floor(40.0)
	var people: Array[Person] = []
	for i in 9:
		people.append(_person(Vector3(i * 2.0 - 8.0, 0, 0)))
	await steps(3)
	for person in people:
		_kill(person, Vector3(0, 0, 2.0))
		check(Ragdoll.active_count() <= Ragdoll.MAX_ACTIVE, "actief: %d" % Ragdoll.active_count())
		await steps(1)
	await steps(420)
	check_equal(Ragdoll.active_count(), 0, "allemaal klaar")
	for person in people:
		check(person.look.bone_position("Head").y < 0.6, "ligt: %.2f" % person.look.bone_position("Head").y)


func test_van_de_stoel() -> void:
	add_floor()
	var person := _person(Vector3.ZERO)
	person.sit_at(Transform3D.IDENTITY)
	await steps(30)
	_kill(person, Vector3(2.5, 0, 0))
	check(await _rest(person.look), "komt tot rust")
	for bone in BONES:
		check(person.look.bone_position(bone).y > -0.03, "%s boven de vloer" % bone)


func test_bijkomen() -> void:
	add_floor()
	for wait: int in [400, 40]: # in rust, en nog tijdens het vallen
		var person := _person(Vector3(wait * 0.01, 0, 0))
		_follow_body(person)
		await steps(5)
		person.knock_out(60.0)
		person.look.recover() # was niet slap: doet niets
		person.look.play(CharacterLook.Action.IDLE)
		person.look.go_limp(Vector3(0, 0, 2), person.global_position + Vector3.UP * 1.4)
		await steps(wait)
		var before := person.look.bone_position("Head")
		person.look.recover(0.3)
		check(not person.look.is_limp, "niet meer slap")
		await steps(2)
		check(person.look.bone_position("Head").distance_to(before) < 0.5, "springt niet overeind")
		await steps(200)
		check(person.look.bone_position("Head").y > 1.2, "staat weer: %.2f" % person.look.bone_position("Head").y)
		check_equal(person.look.action, CharacterLook.Action.IDLE, "en doet niets")


func test_losse_spullen_vallen() -> void:
	add_floor()
	var look: CharacterLook = preload("res://people/look/character_look.tscn").instantiate()
	stage.add_child(look)
	look.apply(Appearance.consultant())
	await steps(5)
	look.go_limp(Vector3(0, 0, 2), Vector3.UP)
	var items := stage.find_children("*", "LooseItem", true, false)
	check(items.size() >= 2, "klembord en potlood: %d" % items.size())
	await steps(300)
	for item: LooseItem in items:
		check(item.global_position.y > -0.01 and item.global_position.y < 0.5, "ligt op de vloer: %.2f" % item.global_position.y)


# --- Raakreacties ---

func test_ruk_en_wankelen() -> void:
	add_floor()
	var person := _person(Vector3.ZERO)
	await steps(5)
	person.look.flinch(Vector3.BACK, 1.0)
	check(person.look._language._jerk_speed[0].x > 0.0, "romp naar achteren")
	check(not person.look.is_busy(), "de animatie loopt door")
	person.look.stagger(Vector3.RIGHT)
	check(person.look.is_busy(), "wankelt")
	check_equal(person.look._player.current_animation, "stagger_right", "goede kant")
	await steps(90)
	check(not person.look.is_busy(), "klaar")
	check(person.look._language._jerk[0].length() < 1.0, "ruk uitgedempt")


func test_gebaren_verstoren_de_animatie_niet() -> void:
	add_floor()
	var person := _person(Vector3.ZERO)
	await steps(30)
	person.look._language._calm = 1.0
	check(person.look._language.gesture(), "begint een gebaar")
	await steps(30)
	check_equal(person.look._player.current_animation, "idle", "clip blijft")
	check(person.look.bone_position("Wrist.R").y < 1.2, "botten van de animatie zelf")
	person.walk_to(Vector3(4, 0, 0))
	await steps(60)
	check(not person.look._language.is_gesturing(), "lopend geen gebaar")


# --- Afwerkingen ---

func test_alle_afwerkingen() -> void:
	# A finisher is never the same twice; forget the last one from an earlier file.
	Finisher._last.clear()
	add_floor(60.0)
	_wall(Vector3(0, 1.5, 0.9), Vector3(50, 3, 0.25))
	var x := -20.0
	for variant: StringName in Finisher.PENCIL + Finisher.CLIPBOARD:
		var person := _person(Vector3(x, 0, 0))
		var attacker := Node3D.new()
		attacker.position = Vector3(x, 0, -0.9)
		stage.add_child(attacker)
		await steps(3)
		Finisher.forced = variant
		var tool: StringName = &"pencil" if variant in Finisher.PENCIL else &"clipboard"
		check_equal(Finisher.play(person, attacker, tool).variant, variant, "variant")
		_kill(person, Vector3(0, 0, 2.5))
		check(person.health.is_dead, "dood")
		check(await until(func() -> bool: return person.look.is_limp, 1.0), "%s valt binnen een seconde" % variant)
		check(await _rest(person.look), "%s komt tot rust" % variant)
		check(person.look.bone_position("Hips").y < 0.6, "%s ligt: %.2f" % [variant, person.look.bone_position("Hips").y])
		x += 5.0
	var heads := stage.find_children("*", "LooseItem", true, false).filter(func(item: LooseItem) -> bool: return item.mass > 3.0)
	check_equal(heads.size(), 1, "een los hoofd")
	check(heads[0].global_position.y > 0.05, "het hoofd ligt op de vloer")


func test_nooit_twee_keer_dezelfde() -> void:
	add_floor(60.0)
	var last: StringName = &""
	for i in 12:
		var person := _person(Vector3(i * 1.5 - 9.0, 0, 0))
		var finisher := Finisher.play(person, null, &"clipboard")
		check(finisher.variant != last, "twee keer %s" % last)
		last = finisher.variant
	await steps(60)


# --- Bloed ---

func test_spatten_en_sporen_blijven_begrensd() -> void:
	add_floor(60.0)
	_wall(Vector3(0, 1.5, 1.0), Vector3(12, 3, 0.25))
	Gore.spray(stage, Vector3(0, 1.3, 0), Vector3.BACK, 1.0)
	await steps(90)
	var layer := BloodLayer.of(stage)
	check(layer.splat_count() > 10, "vlekken: %d" % layer.splat_count())
	check(not layer._on_walls.is_empty(), "ook op de muur")
	check(get_tree().get_nodes_in_group("stains").all(func(stain: Stain) -> bool: return stain.is_suspicious), "verdacht")
	for i in 60:
		Gore.spray(stage, Vector3(randf_range(-20, 20), 1.3, randf_range(-20, 20)), Vector3.RIGHT.rotated(Vector3.UP, i), 1.0)
		await steps(3)
	await steps(90)
	check(get_tree().get_node_count_in_group("stains") <= Stain.MAX_STAINS + 1, "sporen: %d" % get_tree().get_node_count_in_group("stains"))
	check(layer.splat_count() <= BloodLayer.MAX_SPLATS + BloodLayer.MAX_WALL, "vlekken begrensd")
	check_equal(layer.flying_count(), 0, "alles is geland")


func test_bloed_van_een_ongeval_is_niet_verdacht() -> void:
	add_floor()
	Gore.pool(stage, Vector3.ZERO, 0.5)
	var stains := get_tree().get_nodes_in_group("stains")
	check(stains.size() == 1 and not stains[0].is_suspicious, "een spoor, niet verdacht")


func test_druppelspoor() -> void:
	add_floor()
	var person := _person(Vector3(-5, 0, 0))
	Gore.trail(person, 1.0, 5.0)
	person.walk_to(Vector3(4, 0, 0))
	await steps(400)
	check(BloodLayer.of(person).splat_count() >= 6, "druppels: %d" % BloodLayer.of(person).splat_count())
	check(person.get_node_or_null("BloodTrail") == null, "houdt vanzelf op")


func test_voetstappen_vervagen() -> void:
	add_floor(60.0)
	Gore.pool(stage, Vector3(2, 0, 0), 0.4, 0, Gore.BLOOD, true)
	var person := _person(Vector3.ZERO)
	person.walk_to(Vector3(14, 0, 0))
	await steps(600)
	var count := BloodLayer.of(person).print_count()
	check(count >= BloodySoles.STEPS and count <= BloodySoles.STEPS + 3, "afdrukken: %d" % count)


func test_dweilen_haalt_het_bloed_echt_weg() -> void:
	add_floor()
	Gore.pool(stage, Vector3.ZERO, 0.4, 6)
	Gore.pool(stage, Vector3(5, 0, 0), 0.4, 0)
	Gore.spray(stage, Vector3(0, 1, 0), Vector3.FORWARD, 1.0)
	await steps(120)
	var layer := BloodLayer.of(stage)
	check(layer.count_near(Vector3.ZERO, 4.0) > 0, "er liggen spatten")
	Gore.wipe(get_tree(), Vector3.ZERO, 4.0)
	await steps(2)
	check_equal(get_tree().get_nodes_in_group("blood_pools").size(), 1, "alleen de plas verderop ligt er nog")
	check_equal(layer.count_near(Vector3.ZERO, 4.0), 0, "spatten weg")
