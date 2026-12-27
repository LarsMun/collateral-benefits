class_name DossierTexts
extends RefCounted
## Alle teksten van het dossier, geschreven door de AI van het bedrijf. Droog en
## opgewekt. Grappen gaan over kantoor, nooit over hoe iemand eruitziet, en de
## redenen mogen niet op een aanwijzing lijken.

const DEPARTMENTS: Array[String] = [
	"Strategische Herhaling",
	"Interne Externe Zaken",
	"Nazorg Vooroverleg",
	"Formulierenbeheer (concept)",
	"Synergie en Overige",
	"Draagvlak en Bijlagen",
	"Tijdelijke Structuren (vast)",
	"Kwaliteit van Rapportages over Kwaliteit",
]

const REASONS: Array[String] = [
	"Efficiëntie ligt 3,2% onder die van de plantenbak. De plantenbak groeit wel.",
	"Meldde zeven weken op rij \"geen bijzonderheden\". Dat is bijzonder.",
	"Vulde het formulier tegen formulieren in tweevoud in. Drievoud is verplicht.",
	"Scoort een 6,8 op enthousiasme. De norm is 7, spontaan.",
	"Las de mail over te lange mails niet uit.",
	"Had vorig kwartaal 11 minuten niets te verbeteren. Dit is onderzocht en onjuist.",
	"De functie is overgenomen door een spreadsheet. De spreadsheet heeft er zin in.",
	"Stelde in een vergadering een vraag waarop een antwoord nodig was.",
	"Kost jaarlijks 4% meer dan niemand.",
	"Nam verlof op. Het verlof was toegekend, maar niet bedoeld.",
	"Rondde de teambuilding af zonder meetbaar gebouwd team.",
	"Haalde alle doelen. De doelen zijn met terugwerkende kracht verhoogd.",
	"Rapporteert volgens het organogram aan zichzelf. De samenwerking verloopt stroef.",
	"Draagt 0,0 bij aan de synergie. Dit is naar boven afgerond.",
	"Klikte bij het privacybeleid op \"meer informatie\".",
	"Vond de tevredenheidsenquête \"prima\". Dat was geen van de opties.",
]

const CLOSINGS: Array[String] = [
	"Bedankt voor uw flexibele inzet!",
	"Samen maken we het overzichtelijk!",
	"Uw mening telt. Dit is geen enquête.",
	"Fijn dat u er bent. Voor nu.",
	"Denk aan de plantenbak: print bewust.",
]

const STAMPS: Array[String] = ["GOEDGEKEURD", "AKKOORD", "VERWERKT"]

const TOP_COLOR: Array[String] = [
	"Draagt {verbogen} bovenkleding. Niet aangevraagd, wel waargenomen.",
	"Bovenkleding: {kleur}. Het kledingbeleid zwijgt hierover.",
	"Verschijnt in {verbogen} bovenkleding. Toestemming is niet gevonden.",
]
const TOP_KIND: Array[String] = [
	"Draagt {stuk}. De kledingcommissie beraadt zich.",
	"Kwam vandaag in {stuk}. Voor zover bekend vrijwillig.",
	"Gesignaleerd in {stuk}, tijdens kantooruren.",
]
const HAIR: Array[String] = [
	"Heeft {kleur} haar. Bron: drie camera's en een enquête.",
	"Haarkleur volgens camera 4: {kleur}.",
	"Heeft {kleur} haar, ook na herhaalde controle.",
]
const BALD: Array[String] = [
	"Is kaal. Bron: drie camera's en een enquête.",
	"Haarkleur: niet van toepassing. Het formulier accepteert dit.",
	"Is kaal. Het veld \"haarkleur\" blijft dus leeg.",
]
const GLASSES: Array[String] = [
	"Draagt een bril. Las de huisregels desondanks niet.",
	"Draagt een bril. Deze staat niet op de inventarislijst.",
	"Draagt een bril, ook buiten vergaderingen.",
]
const NO_GLASSES: Array[String] = [
	"Draagt geen bril. De aanvraag is ook nooit ontvangen.",
	"Bril: geen. Wel gecontroleerd.",
	"Werkt zonder bril. Dit is genoteerd.",
]
const FACIAL_HAIR: Array[String] = [
	"Draagt een {wat}, ook tijdens kantooruren.",
	"Heeft een {wat}. Deze ontbreekt op de personeelspas.",
	"Aanwezig op camera 4: één {wat}.",
]
const TROUSERS: Array[String] = [
	"Draagt een {stuk}, volgens camera 2.",
	"Een {stuk} is waargenomen bij de lift, met deze persoon erin.",
	"Kwam binnen in een {stuk}. Niet tussentijds gewisseld.",
]
const HEADSET: Array[String] = [
	"Draagt een headset. Er is niet altijd iemand aan de lijn.",
	"Draagt een headset. Het gesprek duurt nu elf dagen.",
	"Draagt een headset, vermoedelijk tegen collega's.",
]
const TIE: Array[String] = [
	"Draagt een stropdas. Het nut wordt nog onderzocht.",
	"Draagt een stropdas, zonder aanwijsbare aanleiding.",
	"Stropdas: aanwezig. Motivatie: onbekend.",
]
const LANYARD: Array[String] = [
	"Draagt een pasje aan een keycord. Het pasje werkt niet.",
	"Draagt een keycord van een congres dat niet doorging.",
	"Pasje aan keycord: aanwezig, ondersteboven.",
]

const BEHAVIOUR: Dictionary[StaffProfile.Personality, Array] = {
	StaffProfile.Personality.COFFEE: [
		"Is vaker bij het koffieapparaat dan bij het bureau.",
		"Haalt negen koffie per dag. Het apparaat maakt zich zorgen.",
		"Haalt steeds koffie en noemt dat \"overleg\".",
	],
	StaffProfile.Personality.SMOKER: [
		"Neemt elf rookpauzes per dag. Twee zijn begroot.",
		"Is vaak op het rookbalkon. Noemt dit een externe afspraak.",
		"Vergadert bij voorkeur op het rookbalkon, alleen.",
	],
	StaffProfile.Personality.TALKER: [
		"Houdt collega's van het werk met lange gesprekken.",
		"Begint gesprekken zonder agenda of eindtijd.",
		"Praat met iedereen. Niemand kwam ertussen om te klagen.",
	],
	StaffProfile.Personality.PANICKER: [
		"Raakt snel in paniek. De brandoefening van maart loopt nog.",
		"Rent eerst en leest daarna de procedure.",
		"Schrikt van alles. Ook van dit dossier, naar verwachting.",
	],
}
## Vager: past bij twee soorten gedrag.
const BREAKS: Array[String] = [
	"Neemt meer pauzes dan de cao kan verklaren.",
	"Is zelden aan het eigen bureau te vinden.",
	"Is vaak weg van de werkplek. De stoel presteert wel.",
]
const UNREST: Array[String] = [
	"Brengt onrust op de afdeling. Een formulier hiervoor is in de maak.",
	"Is op de hele verdieping te horen.",
	"Voldoet niet aan de norm voor kalm aanwezig zijn.",
]

const WINDOW: Array[String] = [
	"Zit bij het raam, hoewel daar niets te zien is.",
	"Werkt bij het raam. Het daglicht wordt verrekend met het loon.",
	"Werkplek: aan het raam. Kijkt soms naar buiten. Daar is niets.",
]
const NO_WINDOW: Array[String] = [
	"Zit niet bij het raam. Het verzoek loopt sinds 2019.",
	"Werkplek: niet aan het raam. Plaats 412 op de wachtlijst.",
	"Heeft geen plek bij het raam. Dit was een beloning.",
]

const TITLE: Array[String] = [
	"Functie: {titel}. Dit veld had zwart moeten zijn.",
	"Werkt als {titel}. U heeft dit niet gelezen.",
	"Noemt zich {titel}. Het systeem spreekt dit niet tegen.",
]
const NAME: Array[String] = [
	"Heet {naam}. De zwarte stift was leeg.",
	"Reageert op de naam {naam}. U heeft dit niet gelezen.",
	"Naam: {naam}. Privacy is belangrijk voor ons.",
]
