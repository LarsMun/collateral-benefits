extends TestCase
## The NPC card: three layers (default, role, personal), empty is not 0, and a
## random field gives the same value for the same seed.


func _card(values: Dictionary) -> NpcCard:
	var card := NpcCard.new()
	for field: StringName in values:
		card.set(field, values[field])
	return card


func test_the_default_card_has_no_empty_fields() -> void:
	var card := NpcCard.default_card()
	check(card != null, "the default card loads")
	for field in NpcCard.FIELDS:
		check(card.entry(field) != null, "the default card fills in %s" % field)


func test_nobody_smokes_by_default() -> void:
	check_equal(NpcCard.resolve(NpcCard.SMOKING, 1), 0, "smoking is 0 on the default card")


func test_an_empty_field_takes_the_layer_above() -> void:
	var default_tempo := NpcCard.resolve(NpcCard.TEMPO, 1)
	check_equal(NpcCard.resolve(NpcCard.TEMPO, 1, NpcCard.new(), NpcCard.new()), default_tempo,
			"empty role and personal card: the default")
	var role := _card({NpcCard.TEMPO: CardValue.fixed(8)})
	check_equal(NpcCard.resolve(NpcCard.TEMPO, 1, role, NpcCard.new()), 8,
			"empty personal card: the role's value")
	check_equal(NpcCard.resolve(NpcCard.TEMPO, 1, role, null), 8, "no personal card: the role's value")


func test_the_most_specific_layer_wins() -> void:
	var role := _card({NpcCard.COFFEE: CardValue.fixed(9)})
	var personal := _card({NpcCard.COFFEE: CardValue.fixed(2)})
	check_equal(NpcCard.resolve(NpcCard.COFFEE, 1, role, personal), 2, "personal over role")
	check(NpcCard.resolve(NpcCard.COFFEE, 1, role) == 9
			and NpcCard.default_card().entry(NpcCard.COFFEE).value != 9, "role over default")
	check_equal(NpcCard.resolve(NpcCard.SMOKING, 1, role, personal), NpcCard.resolve(NpcCard.SMOKING, 1),
			"a field neither fills in still comes from the default")


func test_zero_is_not_empty() -> void:
	var role := _card({NpcCard.SMOKING: CardValue.fixed(7)})
	var never := _card({NpcCard.SMOKING: CardValue.fixed(0)})
	check_equal(NpcCard.resolve(NpcCard.SMOKING, 1, role, never), 0, "a personal 0 overrules the role")
	check_equal(NpcCard.resolve(NpcCard.SMOKING, 1, role, NpcCard.new()), 7, "an empty personal field does not")
	check(never.entry(NpcCard.SMOKING) != null and NpcCard.new().entry(NpcCard.SMOKING) == null,
			"0 is a filled-in field, empty is none")


func test_the_role_carries_a_card() -> void:
	var role := StaffRole.new()
	check(&"card" in role, "a role has a card field")
	check(role.card == null, "and it is empty unless filled in")
	role.card = _card({NpcCard.TALKER: CardValue.fixed(6)})
	check_equal(NpcCard.resolve(NpcCard.TALKER, 1, role.card), 6, "the role's card is a layer")


func test_a_random_field_gives_the_same_value_for_the_same_seed() -> void:
	var personal := _card({NpcCard.WHIMS: CardValue.between(0, 10)})
	var seen := {}
	for seed in 50:
		var first := NpcCard.resolve(NpcCard.WHIMS, seed, null, personal)
		check_equal(NpcCard.resolve(NpcCard.WHIMS, seed, null, personal), first, "seed %d twice" % seed)
		seen[first] = true
	check(seen.size() > 3, "different seeds give different values")


func test_a_random_field_stays_within_its_bounds() -> void:
	var personal := _card({NpcCard.TOILET: CardValue.between(3, 6)})
	var low := 10
	var high := 0
	for seed in 200:
		var number := NpcCard.resolve(NpcCard.TOILET, seed, null, personal)
		low = mini(low, number)
		high = maxi(high, number)
	check(low == 3 and high == 6, "between 3 and 6, both reached (got %d to %d)" % [low, high])


func test_random_works_on_every_layer() -> void:
	var role := _card({NpcCard.BREAKS: CardValue.between(0, 10)})
	var personal := _card({NpcCard.BREAKS: CardValue.between(0, 10)})
	check_equal(NpcCard.resolve(NpcCard.BREAKS, 4, role), NpcCard.resolve(NpcCard.BREAKS, 4, null, personal),
			"the same range gives the same value on the role or the personal card")


func test_another_field_does_not_change_the_value() -> void:
	var alone := _card({NpcCard.PANICKER: CardValue.between(0, 10)})
	var crowded := _card({
		NpcCard.COFFEE: CardValue.between(0, 10),
		NpcCard.PANICKER: CardValue.between(0, 10),
		NpcCard.TALKER: CardValue.between(0, 10),
	})
	for seed in 30:
		NpcCard.resolve(NpcCard.COFFEE, seed, null, crowded)
		check_equal(NpcCard.resolve(NpcCard.PANICKER, seed, null, crowded),
				NpcCard.resolve(NpcCard.PANICKER, seed, null, alone),
				"seed %d: filling in other fields leaves panicker alone" % seed)
