class_name Appearance
extends Resource
## Beschrijving van iemands uiterlijk. Alleen gegevens: CharacterLook toont het.

enum Role { OFFICE, BOSS, CLEANER, GUARD, HANDYMAN }

## Kleuren met [onverbogen, verbogen] naam. Fel rood is gereserveerd voor bloed.
const SUIT_COLORS: Dictionary = {
	"1d2a40": ["donkerblauw", "donkerblauwe"],
	"26282b": ["zwart", "zwarte"],
	"5f656c": ["grijs", "grijze"],
	"4b3a29": ["bruin", "bruine"],
	"34503c": ["groen", "groene"],
	"94855f": ["beige", "beige"],
	"4a3049": ["paars", "paarse"],
	"24555c": ["petrolblauw", "petrolblauwe"],
}
const CASUAL_COLORS: Dictionary = {
	"8f7430": ["okergeel", "okergele"],
	"4f6b48": ["groen", "groene"],
	"3a5876": ["blauw", "blauwe"],
	"5d4466": ["paars", "paarse"],
	"75777a": ["grijs", "grijze"],
	"8a5a3a": ["roestbruin", "roestbruine"],
	"2b2d31": ["zwart", "zwarte"],
	"3f7573": ["zeegroen", "zeegroene"],
	"a59a80": ["beige", "beige"],
}
const SHIRT_COLORS: Dictionary = {
	"c4c5c0": ["wit", "witte"],
	"8fa6ba": ["lichtblauw", "lichtblauwe"],
	"a08fae": ["lila", "lila"],
	"93a585": ["lichtgroen", "lichtgroene"],
	"b9a372": ["zandgeel", "zandgele"],
	"3a3d44": ["donkergrijs", "donkergrijze"],
}
const TIE_COLORS: Dictionary = {
	"8f7430": ["okergeel", "okergele"],
	"2f5a46": ["groen", "groene"],
	"34557c": ["blauw", "blauwe"],
	"5c3a66": ["paars", "paarse"],
	"1b1c1e": ["zwart", "zwarte"],
	"8b8d8e": ["grijs", "grijze"],
}
const TROUSER_COLORS: Dictionary = {
	"26282b": ["zwart", "zwarte"],
	"242f42": ["donkerblauw", "donkerblauwe"],
	"53575c": ["grijs", "grijze"],
	"4a3b2b": ["bruin", "bruine"],
	"857a5c": ["beige", "beige"],
}
const HAIR_COLORS: Dictionary = {
	"15120f": ["zwart", "zwarte"],
	"33231a": ["donkerbruin", "donkerbruine"],
	"5c402a": ["bruin", "bruine"],
	"86532e": ["rossig", "rossige"],
	"a88b55": ["blond", "blonde"],
	"77797a": ["grijs", "grijze"],
	"bcbbb5": ["wit", "witte"],
}
const SKIN_TONES: Array[String] = [
	"dcb79b", "d2a586", "c69a78", "b88962", "a87850",
	"936442", "7d5236", "68422c", "523424", "3f291e",
]
const SHOE_COLORS: Array[String] = ["1c1c1d", "2c211a", "3a3c40"]

## Vanaf deze score zijn twee mensen op speelafstand uit elkaar te houden.
const DISTINCT_SCORE := 4

@export var model: StringName = &"men"
@export_group("Onderdelen")
## Namen uit CharacterParts.MODELS[model].
@export var head: StringName = &"parted"
@export var top: StringName = &"suit"
@export var legs: StringName = &"slacks"
@export var shoes: StringName = &"dress"
@export_group("Kleuren")
@export var skin_color: Color = Color("c69a78")
@export var hair_color: Color = Color("33231a")
@export var top_color: Color = Color("5f656c")
@export var shirt_color: Color = Color("c4c5c0")
@export var tie_color: Color = Color("1b1c1e")
@export var trouser_color: Color = Color("5f656c")
@export var shoe_color: Color = Color("1c1c1d")
@export_group("Accessoires")
@export var has_moustache: bool = false
@export var has_glasses: bool = false
@export var has_lanyard: bool = false
@export var has_headset: bool = false
## Pet, insigne en portofoon van de bewaking.
@export var has_guard_gear: bool = false
## Pet en gereedschapsgordel van de klusjesman.
@export var has_tool_gear: bool = false
## Klembord en potlood van de consultant.
@export var has_clipboard: bool = false
@export_group("Postuur")
@export_range(0.92, 1.08) var height_factor: float = 1.0
@export_range(0.9, 1.25) var build_factor: float = 1.0


static func random(rng: RandomNumberGenerator, role: Role = Role.OFFICE) -> Appearance:
	var look := Appearance.new()
	var models := CharacterParts.available_models()
	look.model = models[rng.randi_range(0, models.size() - 1)]
	look.skin_color = Color(_pick(rng, SKIN_TONES))
	look.hair_color = _random_hair(rng, look.skin_color)
	look.head = _pick(rng, CharacterParts.MODELS[look.model]["heads"].keys())
	look.shoe_color = Color(_pick(rng, SHOE_COLORS))
	look.height_factor = rng.randf_range(0.93, 1.07)
	look.build_factor = _pick(rng, [0.93, 1.0, 1.0, 1.07, 1.18])
	look.has_glasses = rng.randf() < 0.35
	look.has_moustache = look.can_have_moustache() and rng.randf() < 0.25
	match role:
		Role.OFFICE: look._dress_office(rng)
		Role.BOSS: look._dress_boss(rng)
		Role.CLEANER: look._dress_cleaner(rng)
		Role.GUARD: look._dress_guard(rng)
		Role.HANDYMAN: look._dress_handyman(rng)
	return look


## Groep mensen die onderling uit elkaar te houden zijn. Gebruik dit voor een
## afdeling; losse aanroepen van random kunnen op elkaar lijken. `others` zijn
## mensen die er al rondlopen.
static func random_group(rng: RandomNumberGenerator, role: Role, count: int,
		others: Array[Appearance] = []) -> Array[Appearance]:
	var result: Array[Appearance] = []
	for i in count:
		var best: Appearance = null
		var best_score := -1
		for attempt in 60:
			var candidate := random(rng, role)
			var score := 1000
			for other: Appearance in others + result:
				score = mini(score, candidate.difference(other))
			if score > best_score:
				best = candidate
				best_score = score
			if score >= DISTINCT_SCORE:
				break
		result.append(best)
	return result


## De speler: zo gewoon dat niemand hem onthoudt.
static func consultant() -> Appearance:
	var look := Appearance.new()
	look.tie_color = Color("8b8d8e")
	look.height_factor = 0.97
	look.build_factor = 0.95
	look.has_clipboard = true
	return look


## Kleur van een vak uit CharacterParts.
func color_of(slot: StringName) -> Color:
	match slot:
		&"skin": return skin_color
		&"hair": return hair_color
		&"brows": return hair_color.darkened(0.25)
		&"top": return top_color
		&"top_light": return top_color.lightened(0.25)
		&"shirt": return shirt_color
		&"tie": return tie_color
		&"trousers": return trouser_color
		&"shoes": return shoe_color
		&"soles": return shoe_color.darkened(0.4)
		&"eyes": return Color("17120f")
	return Color.MAGENTA


func has_beard() -> bool:
	return CharacterParts.entry(model, "heads", head).get("beard", false)


func is_bald() -> bool:
	return CharacterParts.entry(model, "heads", head).get("bald", false)


func wears_tie() -> bool:
	return has_guard_gear or CharacterParts.entry(model, "tops", top).get("tie", false)


func wears_skirt() -> bool:
	return CharacterParts.entry(model, "legs", legs).get("skirt", false)


func can_have_moustache() -> bool:
	return CharacterParts.MODELS[model].has("moustache") and not has_beard()


## Nederlandse omschrijving voor het dossier. Altijd aanwezig: "persoon", "haar",
## "kleding" en "postuur". Als het van toepassing is: "gezicht", "stropdas",
## "broek" (kan ook een rok zijn) en "accessoire".
func describe() -> Dictionary:
	var result: Dictionary = {"persoon": CharacterParts.MODELS[model]["person"]}
	var style: String = CharacterParts.entry(model, "heads", head)["style"]
	result["haar"] = style if is_bald() else "%s %s" % [_name_of(hair_color, HAIR_COLORS), style]
	if has_beard():
		result["gezicht"] = "baard"
	elif has_moustache:
		result["gezicht"] = "snor"

	var part := CharacterParts.entry(model, "tops", top)
	var noun: String = part["noun"]
	var matching := top_color.is_equal_approx(trouser_color)
	if top == &"suit" and not matching:
		noun = "colbert"
	elif top == &"suit" and wears_skirt():
		noun = "mantelpak"
	result["kleding"] = "%s %s" % [_name_of(top_color, _top_palette(), not part.get("het", false)), noun]
	if has_guard_gear:
		result["kleding"] = "uniform van de beveiliging"
	if wears_tie():
		result["stropdas"] = "%s stropdas" % _name_of(tie_color, TIE_COLORS, true)
	if top != &"dress":
		var palette := _top_palette() if matching else TROUSER_COLORS
		result["broek"] = "%s %s" % [_name_of(trouser_color, palette, true), "rok" if wears_skirt() else "broek"]
	result["postuur"] = _describe_build()

	var extras: PackedStringArray = []
	if has_glasses:
		extras.append("een bril")
	if has_lanyard:
		extras.append("een pasje aan een keycord")
	if has_headset:
		extras.append("een headset")
	if has_guard_gear or has_tool_gear:
		extras.append("een pet")
	if has_tool_gear:
		extras.append("een gereedschapsgordel")
	if has_clipboard:
		extras.append("een klembord")
	if not extras.is_empty():
		result["accessoire"] = "draagt " + " en ".join(extras)
	return result


## Naam van de kleur van zijn bovenkleding, bijvoorbeeld "zeegroen" of "zeegroene".
func top_color_name(inflected: bool = false) -> String:
	return _name_of(top_color, _top_palette(), inflected)


func hair_color_name() -> String:
	return _name_of(hair_color, HAIR_COLORS)


## Kleuren die op speelafstand door elkaar te halen zijn, zoals zwart en donkerblauw.
static func colors_alike(a: Color, b: Color) -> bool:
	return _contrast(a, b) <= 0.16


## Hoe verschillend twee mensen ogen. Telt alleen kenmerken die ook in het
## dossier staan, dus huidskleur telt niet mee.
func difference(other: Appearance) -> int:
	var score := 0
	if model != other.model:
		score += 2
	if _contrast(top_color, other.top_color) > 0.16:
		score += 2
	if model == other.model and _mesh_name("tops", top) != other._mesh_name("tops", other.top):
		score += 2
	if is_bald() != other.is_bald():
		score += 2
	elif not is_bald():
		score += 2 if _contrast(hair_color, other.hair_color) > 0.2 else 0
		score += 1 if _mesh_name("heads", head) != other._mesh_name("heads", other.head) else 0
	score += 1 if has_beard() != other.has_beard() else 0
	score += 1 if has_glasses != other.has_glasses else 0
	score += 1 if has_headset != other.has_headset else 0
	score += 1 if wears_skirt() != other.wears_skirt() else 0
	score += 1 if _contrast(trouser_color, other.trouser_color) > 0.16 else 0
	score += 1 if absf(build_factor - other.build_factor) > 0.12 else 0
	score += 1 if absf(height_factor - other.height_factor) > 0.08 else 0
	score += 3 if has_guard_gear != other.has_guard_gear else 0
	score += 3 if has_tool_gear != other.has_tool_gear else 0
	return score


func is_distinct_from(other: Appearance) -> bool:
	return difference(other) >= DISTINCT_SCORE


func _dress_office(rng: RandomNumberGenerator) -> void:
	var options: Array = []
	for id: StringName in [&"suit", &"suit", &"shirt_tie", &"shirt", &"sweater", &"polo", &"dress"]:
		if CharacterParts.has_entry(model, "tops", id):
			options.append(id)
	top = _pick(rng, options)
	top_color = Color(_pick(rng, _top_palette().keys()))
	shirt_color = Color(_pick(rng, SHIRT_COLORS.keys().slice(0, 5)))
	tie_color = Color(_pick(rng, TIE_COLORS.keys()))
	trouser_color = Color(_pick(rng, TROUSER_COLORS.keys()))
	if top == &"dress" or (top == &"suit" and rng.randf() < 0.7):
		trouser_color = top_color
	elif top != &"suit" and rng.randf() < 0.4:
		legs = &"jeans"
	if top in [&"sweater", &"polo"]:
		shoes = &"casual"
	if CharacterParts.has_entry(model, "legs", &"skirt") and (top == &"dress" or rng.randf() < 0.3):
		legs = &"skirt"
		shoes = &"pumps"
	has_lanyard = rng.randf() < 0.45
	has_headset = rng.randf() < 0.15


func _dress_boss(rng: RandomNumberGenerator) -> void:
	top = &"suit"
	top_color = Color(_pick(rng, ["26282b", "1d2a40", "4a3049"]))
	trouser_color = top_color
	# Goudgeel als vast kenmerk: stropdas bij hem, blouse bij haar.
	tie_color = Color("8f7430")
	shirt_color = Color("c4c5c0") if wears_tie() else Color("a58638")
	shoe_color = Color("1c1c1d")
	if rng.randf() < 0.7:
		hair_color = Color(_pick(rng, ["77797a", "bcbbb5"]))
	build_factor = rng.randf_range(1.12, 1.2)
	height_factor = rng.randf_range(1.0, 1.06)


func _dress_cleaner(rng: RandomNumberGenerator) -> void:
	top = &"work"
	legs = &"work"
	shoes = &"boots"
	top_color = Color("35625f")
	trouser_color = top_color
	shirt_color = Color("a08d62")
	shoe_color = Color("3a3c40")
	build_factor = minf(build_factor, 1.1)
	has_lanyard = rng.randf() < 0.3


func _dress_guard(rng: RandomNumberGenerator) -> void:
	head = _pick(rng, _heads_for_cap())
	has_moustache = has_moustache and can_have_moustache()
	top = &"shirt_tie" if CharacterParts.has_entry(model, "tops", &"shirt_tie") else &"shirt"
	top_color = Color("8fa6ba")
	tie_color = Color("1b1c1e")
	trouser_color = Color("242f42")
	shoes = &"boots"
	shoe_color = Color("1c1c1d")
	has_guard_gear = true
	build_factor = rng.randf_range(1.05, 1.16)


func _dress_handyman(rng: RandomNumberGenerator) -> void:
	head = _pick(rng, _heads_for_cap())
	has_moustache = can_have_moustache() and rng.randf() < 0.6
	top = &"work"
	legs = &"work"
	shoes = &"boots"
	# Nergens anders op de verdieping loopt iemand in het oranje.
	top_color = Color("c07a2c")
	trouser_color = top_color
	shirt_color = Color("c4c5c0")
	shoe_color = Color("2c211a")
	has_tool_gear = true
	build_factor = rng.randf_range(1.02, 1.18)


## Alleen kapsels die onder een pet passen.
func _heads_for_cap() -> Array:
	var heads: Dictionary = CharacterParts.MODELS[model]["heads"]
	return heads.keys().filter(func(id: StringName) -> bool: return heads[id].get("cap", false))


func _mesh_name(group: String, id: StringName) -> String:
	return CharacterParts.entry(model, group, id)["mesh"]


func _top_palette() -> Dictionary:
	if top in [&"shirt", &"shirt_tie"]:
		return SHIRT_COLORS
	return SUIT_COLORS if top in [&"suit", &"dress"] else CASUAL_COLORS


func _describe_build() -> String:
	var length := "gemiddelde lengte"
	if height_factor > 1.035:
		length = "lang"
	elif height_factor < 0.965:
		length = "klein"
	if build_factor > 1.1:
		return length + ", stevig gebouwd"
	if build_factor < 0.96:
		return length + ", tenger"
	return length


static func _random_hair(rng: RandomNumberGenerator, skin: Color) -> Color:
	# Grijs en wit komen bij iedereen voor, blond en ros vooral bij een lichte huid.
	var options: Array = ["15120f", "15120f", "33231a", "33231a", "77797a", "bcbbb5"]
	if skin.get_luminance() > 0.35:
		options.append_array(["5c402a", "5c402a", "86532e", "a88b55", "a88b55"])
	return Color(_pick(rng, options))


static func _pick(rng: RandomNumberGenerator, options: Array) -> Variant:
	return options[rng.randi_range(0, options.size() - 1)]


## Naam van de dichtstbijzijnde kleur in het palet.
static func _name_of(color: Color, palette: Dictionary, inflected: bool = false) -> String:
	var best := ""
	var best_distance := INF
	for html: String in palette:
		var distance := _contrast(color, Color(html))
		if distance < best_distance:
			best_distance = distance
			best = palette[html][1 if inflected else 0]
	return best


static func _contrast(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
