class_name StaffNames
## Namen en functies voor het personeel. Voornamen passen bij het model.

const FIRST_NAMES: Dictionary[StringName, Array] = {
	&"men": ["Joost", "Emre", "Gerrit", "Winston", "Bram", "Karim", "Sjaak", "Ruben", "Dirk-Jan",
			"Ravi", "Teun", "Sybren", "Milan", "Ferdinand", "Ab", "Quinten", "Yusuf", "Wouter",
			"Hein", "Marlon"],
	&"women": ["Anja", "Fatima", "Truus", "Shanice", "Femke", "Priya", "Greet", "Noor", "Wilhelmina",
			"Esra", "Saskia", "Tjitske", "Lotte", "Marjolein", "Soraya", "Bep", "Imke", "Ingeborg",
			"Mei", "Roelien"],
}
const LAST_NAMES: Array[String] = ["Klaphek", "Hoogendam", "Postmaat", "Bolderman", "Kwakernaak",
		"Vredeveld", "Lammertink", "Haverkort", "Blijleven", "Schuddeboom", "Nagelhout",
		"Pannekoek", "Bouzid", "Ramdin", "Terwijn", "van der Meulenbelt", "Kruimelaar", "Yildirim",
		"Drentel", "Zuurbier-Pels", "Oudolf", "Spijkerman", "van Tussenbroek", "Tjoe-A-Fat",
		"Wiebenga", "Karremans", "ten Napel", "Boterblom", "Dral", "Hazelhorst"]
const TITLES: Array[String] = [
	"junior synergiecoördinator",
	"beheerder van het beheer",
	"adviseur overbodige processen",
	"specialist vergaderopvolging",
	"senior medewerker doorschuiven",
	"coördinator tijdelijke oplossingen",
	"formulierenontwerper derde klasse",
	"strategisch notulist",
	"accountmanager interne klanten",
	"medewerker verwachtingsdemping",
	"regisseur van de werkvloer",
	"analist onverklaarbare kosten",
	"teamleider zonder team",
	"projectleider uitgestelde projecten",
	"archivaris lopende zaken",
	"hoofd bijlagen",
	"consulent werkgeluk (deeltijd)",
	"controleur van de controle",
	"kwartiermaker kwartaalcijfers",
	"adviseur interne ruis",
	"beleidsmedewerker beleid",
	"trainer verplichte spontaniteit",
]
const CLEANER_TITLE := "medewerker oppervlaktebeleving"
const HANDYMAN_TITLE := "medewerker uitgesteld onderhoud"
const GUARD_TITLE := "functionaris toegang en uitzicht"
