class_name Career
extends RefCounted
## Hoe ver de speler is en wat hij verdiend heeft, zolang het spel aanstaat.

## Aantal doelwitten per opdracht. EVERYONE is het hele personeel.
const EVERYONE := 0
const TARGETS: Array[int] = [1, 3, EVERYONE]

## Telt vanaf 1.
static var level: int = 1
static var money: int = 0


static func target_count() -> int:
	return TARGETS[clampi(level, 1, TARGETS.size()) - 1]


static func is_last() -> bool:
	return level >= TARGETS.size()


## Uitbetaald en door. Na de laatste opdracht begint het weer bij de eerste.
static func complete(earned: int) -> void:
	money += earned
	level = 1 if is_last() else level + 1


## Bedrag in de taal van de speler: €1,500 of €1.500.
static func euros(amount: int) -> String:
	var digits := str(absi(amount))
	var result := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			result += "." if TranslationServer.get_locale().begins_with("nl") else ","
		result += digits[i]
	return "€" + result
