class_name IncidentReport
extends PanelContainer
## Ongevallenmelding na afloop van een ronde. Nieuwe doodsoorzaak? Voeg hieronder
## teksten toe onder dezelfde naam als de oorzaak die take_damage() meekrijgt.

const EMPLOYEES: Array[String] = [
	"G. de Boer, beveiliger niveau 2",
	"R. Pietersen, beveiliger niveau 1",
	"H. Vos, medewerker van de maand",
	"K. Smeets, nog in proeftijd",
]

const EMPLOYEE_TEXTS: Dictionary[StringName, Array] = {
	&"press": [
		"Medewerker is per direct platter in de organisatie komen te staan.",
		"Medewerker kon de werkdruk niet aan.",
		"Medewerker past nu wel in het archief.",
	],
	&"bullet": [
		"Medewerker heeft het pand verlaten. Zijn lichaam volgt later.",
		"Medewerker is doorgeschoten in zijn functie.",
	],
	&"shredder": [
		"Medewerker is conform de AVG vernietigd.",
		"Medewerker is opgesplitst in kleinere, beter beheersbare onderdelen.",
	],
	&"fall": [
		"Medewerker is een paar niveaus gezakt.",
		"Medewerker is in een gat in de begroting gevallen.",
	],
	&"coffee": [
		"Medewerker heeft zijn pauze niet overleefd. Pauze wordt ingehouden.",
		"Koffie was aan de sterke kant. Medewerker niet.",
	],
	&"colleague": [
		"Medewerker kreeg directe feedback van collega's.",
		"Medewerker paste niet meer in het team. Het team was unaniem.",
	],
	&"explosion": [
		"Medewerker is per direct uit elkaar gegaan met de organisatie.",
		"Medewerker is op meerdere afdelingen tegelijk inzetbaar.",
	],
}

const PLAYER_TEXTS: Dictionary[StringName, Array] = {
	&"press": [
		"Indringer heeft de werking van de pers persoonlijk vastgesteld.",
		"Indringer stond onder druk. Even.",
	],
	&"bullet": [
		"Indringer is conform protocol 9 mm verwelkomd.",
		"Bezoeker had geen afspraak.",
	],
	&"shredder": [
		"Indringer is verwerkt bij het oud papier.",
	],
	&"fall": [
		"Indringer heeft het souterrain gevonden.",
	],
	&"coffee": [
		"Indringer had om decaf moeten vragen.",
	],
	&"explosion": [
		"Indringer heeft zich breed gemaakt.",
	],
}

const UNKNOWN := "Oorzaak onbekend. Dossier gesloten wegens lunch."

@onready var _title: Label = $Margin/Lines/Title
@onready var _body: Label = $Margin/Lines/Body
@onready var _stamp: Label = $Margin/Lines/Stamp
@onready var _hint: Label = $Margin/Lines/Hint


func show_success(cause: StringName, bullets_used: int, seconds: float,
		has_next: bool, closing_note: String = "") -> void:
	_title.text = "ONGEVALLENMELDING"
	_body.text = "Betreft: %s\n\n%s\n\nMunitie verbruikt: %d\nVerloren arbeidstijd: %d sec." % [
		EMPLOYEES.pick_random(), _pick(EMPLOYEE_TEXTS, cause), bullets_used, roundi(seconds)]
	if closing_note:
		_body.text += "\n\n" + closing_note
	_stamp.text = "VACATURE GEOPEND"
	_hint.text = "E: volgende kamer   |   R: opnieuw" if has_next else "R: opnieuw"
	_open()


func show_failure(cause: StringName) -> void:
	_title.text = "BEZOEKERSREGISTRATIE"
	_body.text = "Betreft: onbekende bezoeker\n\n%s" % _pick(PLAYER_TEXTS, cause)
	_stamp.text = "AFGEHANDELD"
	_hint.text = "R: opnieuw"
	_open()


func _pick(texts: Dictionary[StringName, Array], cause: StringName) -> String:
	return texts[cause].pick_random() if texts.has(cause) else UNKNOWN


func _open() -> void:
	visible = true
	Sfx.play_ui(self, &"stamp")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
