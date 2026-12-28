class_name Texts
extends Object
## Alle tekst die de speler ziet, uit text/*.csv. Eén code per tekst; varianten
## heten CODE_1, CODE_2, enzovoort. Een variant erbij is dus één regel erbij.


static func has(key: StringName) -> bool:
	return String(TranslationServer.translate(key)) != String(key)


static func one(key: StringName, values: Dictionary = {}) -> String:
	return String(TranslationServer.translate(key)).format(values)


## Hoeveel varianten er zijn van een code.
static func count(key: String) -> int:
	var found := 0
	while has(StringName("%s_%d" % [key, found + 1])):
		found += 1
	return found


static func all(key: String, values: Dictionary = {}) -> Array[String]:
	var texts: Array[String] = []
	for i in count(key):
		texts.append(one(StringName("%s_%d" % [key, i + 1]), values))
	return texts


## Een willekeurige variant. Met `rng` steeds dezelfde bij dezelfde seed.
static func pick(key: String, values: Dictionary = {}, rng: RandomNumberGenerator = null) -> String:
	var total := count(key)
	if total == 0:
		return one(key, values)
	var number := (rng.randi() if rng != null else randi()) % total + 1
	return one(StringName("%s_%d" % [key, number]), values)
