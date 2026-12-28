class_name Dossier
extends RefCounted
## De opdracht: wie het doelwit is en de aanwijzingen die samen precies één
## persoon op de verdieping aanwijzen.

## Zo ver mag een bureau van een raamplek staan om "bij het raam" te heten.
const WINDOW_DISTANCE := 3.0
const REDACTED := "█"

var target: StaffProfile
var clues: Array[Clue] = []
## Dossiernummer, bijvoorbeeld "PO-4417-B".
var number: String
var department: String
## Functietitel met zwarte balken (REDACTED).
var redacted_title: String
var reason: String
var outcome: String = "termination"
## Vage omschrijving van de oorzaak die het plan voorschrijft, zie ChairPlan.
var wanted_cause: String = "zittend"
var closing: String
var stamp: String


## Kiest een doelwit onder de medewerkers. `spots` zijn de plekken op de
## verdieping; zonder is er geen aanwijzing over de werkplek. Geeft null als er
## geen medewerkers zijn.
static func create(profiles: Array[StaffProfile], rng: RandomNumberGenerator,
		spots: Array = []) -> Dossier:
	var candidates: Array[StaffProfile] = profiles.filter(func(profile: StaffProfile) -> bool:
		return profile.job == StaffProfile.Job.EMPLOYEE)
	if candidates.is_empty():
		push_warning("Geen medewerkers om een dossier over te maken.")
		return null
	_shuffle(candidates, rng)

	var result := Dossier.new()
	# Eerst iemand bij wie geen enkele aanwijzing hem al verraadt.
	for candidate in candidates:
		result.clues = _choose(_candidate_clues(candidate, rng, spots), candidate, profiles, rng, true)
		if not result.clues.is_empty():
			result.target = candidate
			break
	if result.target == null:
		result.target = candidates[0]
		result.clues = _fallback(result.target, profiles, rng, spots)

	result.number = "PO-%04d-%s" % [rng.randi_range(1000, 9999), _pick(rng, ["A", "B", "C", "X"])]
	result.department = _pick(rng, DossierTexts.DEPARTMENTS)
	result.redacted_title = redact(result.target.title)
	result.reason = _pick(rng, DossierTexts.REASONS)
	result.closing = _pick(rng, DossierTexts.CLOSINGS)
	result.stamp = _pick(rng, DossierTexts.STAMPS)
	return result


## Wie aan alle aanwijzingen voldoet.
static func matching(with_clues: Array[Clue], profiles: Array[StaffProfile]) -> Array[StaffProfile]:
	return profiles.filter(func(profile: StaffProfile) -> bool:
		return with_clues.all(func(clue: Clue) -> bool: return clue.matches(profile)))


## Lakt het grootste deel van het langste woord zwart.
static func redact(title: String) -> String:
	if title.strip_edges().is_empty():
		return REDACTED.repeat(12)
	var words := title.split(" ", false)
	var longest := 0
	for i in words.size():
		if words[i].length() > words[longest].length():
			longest = i
	var hidden := ceili(words[longest].length() * 0.6)
	words[longest] = REDACTED.repeat(hidden) + words[longest].substr(hidden)
	return " ".join(words)


## Beste drie of vier aanwijzingen die samen alleen het doelwit aanwijzen, of
## leeg. Streng: geen enkele aanwijzing wijst hem in zijn eentje al aan.
static func _choose(options: Array[Clue], who: StaffProfile, profiles: Array[StaffProfile],
		rng: RandomNumberGenerator, strict: bool) -> Array[Clue]:
	var usable: Array[Clue] = options
	if strict:
		usable = options.filter(func(clue: Clue) -> bool: return matching([clue], profiles).size() > 1)
	var best: Array[Clue] = []
	var best_score := -INF
	for bits in range(1, 1 << usable.size()):
		var chosen: Array[Clue] = []
		var kinds: Dictionary[Clue.Kind, bool] = {}
		var score := 0.0
		for i in usable.size():
			if bits & (1 << i):
				chosen.append(usable[i])
				kinds[usable[i].kind] = true
				score += usable[i].weight
		if chosen.size() < 3 or chosen.size() > 4 or kinds.size() != chosen.size():
			continue
		if who.personality != StaffProfile.Personality.NONE and not kinds.has(Clue.Kind.BEHAVIOUR):
			continue
		score = score / chosen.size() + rng.randf()
		if score > best_score and matching(chosen, profiles) == [who]:
			best = chosen
			best_score = score
	return best


## Er valt altijd iets te verzinnen: eerst minder streng, dan alles wat we
## weten, dan de functie en pas als laatste de naam.
static func _fallback(who: StaffProfile, profiles: Array[StaffProfile],
		rng: RandomNumberGenerator, spots: Array) -> Array[Clue]:
	var options := _candidate_clues(who, rng, spots)
	var result := _choose(options, who, profiles, rng, false)
	if not result.is_empty():
		return result

	options.sort_custom(func(a: Clue, b: Clue) -> bool: return a.weight > b.weight)
	if not who.title.is_empty():
		options.append(_clue(Clue.Kind.TITLE, -5, DossierTexts.TITLE, {"titel": who.title}, rng,
				func(profile: StaffProfile) -> bool: return profile.title == who.title))
	options.append(_clue(Clue.Kind.NAME, -5, DossierTexts.NAME, {"naam": who.display_name}, rng,
			func(profile: StaffProfile) -> bool: return profile == who))
	# Drie gewone, aangevuld met alleen wat de groep nog kleiner maakt.
	var kinds: Dictionary[Clue.Kind, bool] = {}
	for clue in options:
		var left := matching(result, profiles).size()
		var last_resort := clue.kind in [Clue.Kind.TITLE, Clue.Kind.NAME]
		if kinds.has(clue.kind) or (left == 1 and (last_resort or result.size() >= 3)):
			continue
		var together: Array[Clue] = result.duplicate()
		together.append(clue)
		if (result.size() < 3 and not last_resort) or matching(together, profiles).size() < left:
			result.append(clue)
			kinds[clue.kind] = true
	return result


## Alles wat er over iemand te melden valt.
static func _candidate_clues(who: StaffProfile, rng: RandomNumberGenerator, spots: Array) -> Array[Clue]:
	var result: Array[Clue] = []
	if who.appearance != null:
		result.append_array(_look_clues(who.appearance, rng))
	result.append_array(_behaviour_clues(who.personality, rng))
	result.append_array(_workplace_clues(who.desk, rng, spots))
	return result


static func _look_clues(look: Appearance, rng: RandomNumberGenerator) -> Array[Clue]:
	var result: Array[Clue] = []
	var top_name := look.top_color_name()
	result.append(_look_clue(Clue.Kind.TOP_COLOR, 3, DossierTexts.TOP_COLOR,
			{"kleur": top_name, "verbogen": look.top_color_name(true)}, rng,
			func(other: Appearance) -> bool:
				return other.top_color_name().contains(top_name) \
						or Appearance.colors_alike(look.top_color, other.top_color)))
	var garment := _garment(look)
	if not garment.is_empty():
		result.append(_look_clue(Clue.Kind.TOP_KIND, 2, DossierTexts.TOP_KIND, {"stuk": garment}, rng,
				func(other: Appearance) -> bool: return _garment(other) == garment))

	if look.is_bald():
		result.append(_look_clue(Clue.Kind.HAIR, 3, DossierTexts.BALD, {}, rng,
				func(other: Appearance) -> bool: return other.is_bald()))
	else:
		var hair_name := look.hair_color_name()
		result.append(_look_clue(Clue.Kind.HAIR, 3, DossierTexts.HAIR, {"kleur": hair_name}, rng,
				func(other: Appearance) -> bool:
					return not other.is_bald() and (other.hair_color_name().contains(hair_name) \
							or Appearance.colors_alike(look.hair_color, other.hair_color))))

	if look.has_beard() or look.has_moustache:
		# Van een afstand is een snor niet van een baard te onderscheiden.
		result.append(_look_clue(Clue.Kind.FACIAL_HAIR, 2, DossierTexts.FACIAL_HAIR,
				{"wat": "baard" if look.has_beard() else "snor"}, rng,
				func(other: Appearance) -> bool: return other.has_beard() or other.has_moustache))
	if look.has_glasses:
		result.append(_look_clue(Clue.Kind.GLASSES, 2, DossierTexts.GLASSES, {}, rng,
				func(other: Appearance) -> bool: return other.has_glasses))
	else:
		result.append(_look_clue(Clue.Kind.NO_GLASSES, -3, DossierTexts.NO_GLASSES, {}, rng,
				func(other: Appearance) -> bool: return not other.has_glasses))
	if look.top != &"dress" and not Appearance.colors_alike(look.top_color, look.trouser_color):
		result.append(_look_clue(Clue.Kind.TROUSERS, 1, DossierTexts.TROUSERS,
				{"stuk": look.describe()["broek"]}, rng,
				func(other: Appearance) -> bool:
					return other.wears_skirt() == look.wears_skirt() \
							and Appearance.colors_alike(other.trouser_color, look.trouser_color)))
	if look.has_headset:
		result.append(_look_clue(Clue.Kind.HEADSET, 1, DossierTexts.HEADSET, {}, rng,
				func(other: Appearance) -> bool: return other.has_headset))
	if look.wears_tie():
		result.append(_look_clue(Clue.Kind.TIE, -3, DossierTexts.TIE, {}, rng,
				func(other: Appearance) -> bool: return other.wears_tie()))
	if look.has_lanyard:
		result.append(_look_clue(Clue.Kind.LANYARD, -3, DossierTexts.LANYARD, {}, rng,
				func(other: Appearance) -> bool: return other.has_lanyard))
	return result


## Een duidelijke aanwijzing en een vage, voor als de duidelijke te veel zegt.
static func _behaviour_clues(personality: StaffProfile.Personality, rng: RandomNumberGenerator) -> Array[Clue]:
	if personality == StaffProfile.Personality.NONE:
		return []
	var pauses: Array = [StaffProfile.Personality.COFFEE, StaffProfile.Personality.SMOKER]
	var noisy: Array = [StaffProfile.Personality.TALKER, StaffProfile.Personality.PANICKER]
	var similar := pauses if personality in pauses else noisy
	return [
		_clue(Clue.Kind.BEHAVIOUR, 3, DossierTexts.BEHAVIOUR[personality], {}, rng,
				func(profile: StaffProfile) -> bool: return profile.personality == personality),
		_clue(Clue.Kind.BEHAVIOUR, 1, DossierTexts.BREAKS if similar == pauses else DossierTexts.UNREST, {}, rng,
				func(profile: StaffProfile) -> bool: return profile.personality in similar),
	]


static func _workplace_clues(desk: StringName, rng: RandomNumberGenerator, spots: Array) -> Array[Clue]:
	var windows: Array = spots.filter(func(spot: Spot) -> bool: return spot.kind == Spot.Kind.WINDOW)
	var near: Dictionary[StringName, bool] = {}
	for spot: Spot in spots:
		if spot.kind == Spot.Kind.DESK:
			near[spot.name] = windows.any(func(window: Spot) -> bool:
				return window.global_position.distance_to(spot.global_position) < WINDOW_DISTANCE)
	if windows.is_empty() or not near.has(desk):
		return []
	var by_window := near[desk]
	return [_clue(Clue.Kind.WORKPLACE, 2, DossierTexts.WINDOW if by_window else DossierTexts.NO_WINDOW, {}, rng,
			func(profile: StaffProfile) -> bool: return near.get(profile.desk) == by_window)]


## Soort bovenkleding, voor zover van een afstand te zien. Leeg voor werkkleding.
static func _garment(look: Appearance) -> String:
	match look.top:
		&"suit": return "een pak of colbert"
		&"shirt", &"shirt_tie": return "een overhemd of blouse"
		&"sweater": return "een capuchontrui"
		&"polo": return "een T-shirt"
		&"dress": return "een jurk"
	return ""


static func _look_clue(kind: Clue.Kind, weight: float, texts: Array, values: Dictionary,
		rng: RandomNumberGenerator, test: Callable) -> Clue:
	return _clue(kind, weight, texts, values, rng, func(profile: StaffProfile) -> bool:
		return profile.appearance != null and test.call(profile.appearance))


static func _clue(kind: Clue.Kind, weight: float, texts: Array, values: Dictionary,
		rng: RandomNumberGenerator, test: Callable) -> Clue:
	return Clue.new(kind, (_pick(rng, texts) as String).format(values), weight, test)


static func _pick(rng: RandomNumberGenerator, options: Array) -> Variant:
	return options[rng.randi_range(0, options.size() - 1)]


## Array.shuffle luistert niet naar onze rng.
static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var item: Variant = items[i]
		items[i] = items[j]
		items[j] = item
