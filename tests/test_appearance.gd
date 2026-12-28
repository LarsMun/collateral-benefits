extends TestCase

const LOOK := preload("res://people/look/character_look.tscn")


func test_same_seed_gives_same_look() -> void:
	for role: Appearance.Role in Appearance.Role.values():
		check_equal(_values(Appearance.random(_rng(42), role)), _values(Appearance.random(_rng(42), role)),
				"Zelfde seed, zelfde uiterlijk")


func test_group_is_distinct() -> void:
	for seed_value in 10:
		var group := Appearance.random_group(_rng(seed_value), Appearance.Role.OFFICE, 12)
		for i in group.size():
			for j in i:
				check(group[i].is_distinct_from(group[j]), "Seed %d: %d en %d lijken te veel op elkaar" % [seed_value, i, j])


func test_men_and_women_in_every_role() -> void:
	var rng := _rng(1)
	for role: Appearance.Role in Appearance.Role.values():
		var women := 0
		for i in 200:
			if Appearance.random(rng, role).model == &"women":
				women += 1
		check(women > 70 and women < 130, "Rol %d: %d van 200 zijn vrouw" % [role, women])


func test_every_part_exists_and_has_a_color() -> void:
	for model in CharacterParts.available_models():
		for group: String in ["heads", "tops", "legs", "shoes"]:
			for id: StringName in CharacterParts.MODELS[model][group]:
				var part := CharacterParts.entry(model, group, id)
				var mesh := CharacterParts.mesh_of(model, part)
				for i in mesh.get_surface_count():
					var material_name := mesh.surface_get_material(i).resource_name
					check(CharacterParts.slot_of(part, material_name) != &"", "%s/%s: geen kleur voor %s" % [model, id, material_name])


func test_no_bright_red_clothes() -> void:
	var rng := _rng(5)
	for role: Appearance.Role in Appearance.Role.values():
		for i in 100:
			var look := Appearance.random(rng, role)
			for color: Color in [look.top_color, look.shirt_color, look.tie_color, look.trouser_color, look.shoe_color]:
				var is_red := color.s > 0.6 and color.v > 0.45 and (color.h < 0.04 or color.h > 0.94)
				check(not is_red, "Fel rood is voor bloed: %s" % color.to_html())


func test_describe() -> void:
	var look := Appearance.consultant()
	var text := look.describe()
	check_equal(text["clothes"], Texts.one("LOOK_SUIT", {"color": Texts.one("COLOR_GREY")}), "Kleding van de consultant")
	look.top_color = Color("34503c")
	text = look.describe()
	check_equal(text["clothes"], Texts.one("LOOK_BLAZER", {"color": Texts.one("COLOR_GREEN")}), "Jasje en broek verschillen")


func test_nederlands_verbuigt() -> void:
	var look := Appearance.consultant()
	look.top = &"sweater"
	TranslationServer.set_locale("nl")
	var hoodie := look.describe()["clothes"]
	look.top = &"suit"
	var suit := look.describe()["clothes"]
	TranslationServer.set_locale("en")
	check(hoodie.ends_with("e capuchontrui"), "de trui: " + hoodie)
	check_equal(suit, "grijs pak", "het pak")
	look.top = &"sweater"
	check(not look.describe()["clothes"].contains("{"), "ook in het Engels: " + look.describe()["clothes"])


func test_actions_play() -> void:
	for model: StringName in CharacterParts.available_models():
		var look := _show(_person(model))
		for action: CharacterLook.Action in CharacterLook.Action.values():
			look.play(action)
			check_equal(look.action, action, "Actie is gestart")
			await steps(12)
			var head := look.bone_position("Head")
			check(head.is_finite(), "Houding klopt niet bij actie %d" % action)
			check(look.duration(action) > 0.0, "Actie %d heeft een duur" % action)


func test_head_height_and_direction() -> void:
	for model: StringName in CharacterParts.available_models():
		for factor: float in [0.93, 1.0, 1.07]:
			var appearance := _person(model)
			appearance.height_factor = factor
			var look := _show(appearance)
			await steps(5)
			var top := look.bone_position("Head_end")
			check(top.y > 1.5 and top.y < 1.95, "%s, factor %.2f: kruin op %.2f m" % [model, factor, top.y])
			check(look.bone_position("Foot.L_end").z < look.bone_position("Foot.L").z, "Voeten wijzen naar -Z")
			check(look.bone_position("Wrist.R").x > 0.0, "Rechterhand zit rechts")


func test_sitting_fits_the_furniture() -> void:
	for model: StringName in CharacterParts.available_models():
		for factor: float in [0.93, 1.07]:
			var appearance := _person(model)
			appearance.height_factor = factor
			var look := _show(appearance)
			look.play(CharacterLook.Action.SIT)
			await steps(40)
			var hips := look.bone_position("Hips")
			check(absf(hips.y - 0.48) < 0.08, "%s: heup op %.2f m" % [model, hips.y])
			check(absf(look.bone_position("Foot.L").y) < 0.05, "%s: voet op de vloer" % model)
			look.play(CharacterLook.Action.TYPE)
			await steps(20)
			var hand := look.bone_position("Middle1.R")
			check(hand.y > 0.74 and hand.y < 0.88, "%s: hand boven het bureau, op %.2f m" % [model, hand.y])
			check(hand.z < -0.3 and hand.z > -0.6, "%s: hand voor het lijf, op %.2f m" % [model, hand.z])


func test_slip_gets_up_again() -> void:
	var look := _show(_person(&"men"))
	var finished: Array = []
	look.action_finished.connect(func(action: CharacterLook.Action) -> void: finished.append(action))
	look.play(CharacterLook.Action.SLIP)
	await steps(60)
	check(look.bone_position("Head").y < 0.4, "Ligt op de grond")
	check(await until(func() -> bool: return not finished.is_empty(), 4.0), "Uitglijden houdt op")
	check_equal(look.action, CharacterLook.Action.IDLE, "Staat daarna weer")
	await steps(20)
	check(look.bone_position("Head").y > 1.4, "Hoofd weer boven")


func test_dying_while_down_stays_down() -> void:
	var look := _show(_person(&"women"))
	look.play(CharacterLook.Action.SLIP)
	await steps(60)
	look.play(CharacterLook.Action.DEAD)
	for i in 30:
		await steps(1)
		check(look.bone_position("Head").y < 0.6, "Komt niet overeind om te sterven")


func test_materials_are_shared() -> void:
	var first := _show(Appearance.consultant())
	var second := _show(Appearance.consultant())
	var path := "Rig/CharacterArmature/Skeleton3D/Suit_Body"
	for i in 4:
		check(first.get_node(path).get_surface_override_material(i) == second.get_node(path).get_surface_override_material(i),
				"Zelfde kleur deelt een materiaal")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _person(model: StringName) -> Appearance:
	var appearance := Appearance.new()
	appearance.model = model
	appearance.head = CharacterParts.MODELS[model]["heads"].keys()[0]
	return appearance


func _show(appearance: Appearance) -> CharacterLook:
	var look: CharacterLook = LOOK.instantiate()
	stage.add_child(look)
	look.apply(appearance)
	return look


func _values(look: Appearance) -> Array:
	var result: Array = []
	for property in look.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			result.append(look.get(property["name"]))
	return result
