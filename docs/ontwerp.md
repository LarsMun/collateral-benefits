# Collateral Benefits: ontwerp

Dit is de leidende versie. Alleen Lars besluit; voorstellen staan apart en worden niet gebouwd voordat hij ja zegt.

## Het spel in het kort

Casual puzzelgame met actie, realtime en isometrisch. Een mengeling van Hitman, Saw en Final Destination, zonder dat het echt sinister wordt. Je bent een consultant met klembord en potlood. De AI van een gigantisch, bureaucratisch bedrijf huurt je in om medewerkers te beoordelen. De uitkomst is altijd dezelfde: termination, vermomd als bedrijfsongeval, omdat mensen nu eenmaal minder efficiënt zijn.

**Gevoel:** rauwe actie, puzzelen en plannen door elkaar. Je moet je een fantastische killer voelen. Het mag nooit statisch zijn: er zit toeval in, en geen moord is precies hetzelfde.

**Toon:** creatief, bloederig, droge humor, enigszins grimmig. Niet overal een grap.

## Besloten

### Wereld en opbouw
- Eén gebouw dat eindeloos omhoog gaat. Eén verdieping is één act: 1. Productie, 2. Testruimtes, 3. Kantoren, 4. Management, 5. Het dak, met helikopters en mensen die van het gebouw vallen.
- Het kantoorlevel (act 3) wordt als eerste gemaakt.
- Buiten het gebouw is niets te zien, alleen een egale schemergloed achter de ramen.
- Het verhaal loopt slecht af: de consultant wordt als laatste weggesaneerd, op de meest lullige manier.
- Uitgave: Steam, rond de €9,99. Engels is de standaardtaal, Nederlands een keuze.

### Een ronde
- Uitzoeken wie het dossier bedoelt, zijn gangen nagaan, toeslaan, en daarna zelf levend naar de lift.
- Aantal doelwitten verschilt per opdracht. Kantoor: 1, dan 3, dan iedereen.
- Er zijn altijd meerdere manieren. Het spel schrijft het doel voor, nooit de methode.
- Ruimtes, functies en looproutes liggen vast. Persoonlijkheid, uiterlijk en doelwit zijn elke keer anders, tenzij je ze vastzet (zie Levels samenstellen).
- De consultant mag overal komen, behalve in de werkplaats van de klusjesman. Hij valt pas op als iemand hem iets ziet doen. Hij loopt of snelwandelt, rennen doet hij nooit.

### Ongevallen zijn puzzels
- Elk ongeval heeft drie vaste stappen, in vrije volgorde. Je krijgt hints, maar niet de stappen zelf. Een gezette stap verschijnt op het klembord.
- Zeven ongevallen: bureaustoel, koffie, computer, raam, taart, zeepsop, kopieerapparaat.

### Vechten
- Potlood: tikken is steken, vasthouden en loslaten is gooien (3 potloden). Rechts is afweren, spatie is wegduiken. Losse kantoorspullen zijn ook wapens. Geen pistool.
- Een steek in de rug en een gegooid potlood zijn altijd dodelijk, ook voor bewakers.
- Mensen vechten terug, gooien, vluchten of halen versterking, en worden zenuwachtiger naarmate er meer doden worden gevonden. Bloed is een spoor.
- Een zichtbaar mes valt op; met F gaat het in de jas.

### Getuigen en geld
- Wie je iets ziet doen, is getuige, ook als hij bewusteloos is. Geruststellen lost het op.
- Een doelwit levert altijd geld op en dat verlies je niet. De bonus voor extra slachtoffers vervalt als er een getuige in leven blijft.
- Bedragen nu: doelwit €1.000, toeslag €250 bij een ongeval of €500 via het complete plan, extra slachtoffer €250.
- Met het geld koop je hints of sla je puzzelstappen over.

### Levels samenstellen (30 december 2026, nog niet gebouwd)
Doel: een level en een missie in elkaar zetten met instellingen, zonder code. Onderdelen: plattegrond (kamers en gangen), inrichting, props, NPC's, reacties en situaties.

**Inrichting**
- Elk stuk inrichting waar iemand iets mee kan doen, is een soort met exemplaren. De soort bepaalt de handelingen, de duur (van minimaal tot maximaal) en het aantal plaatsen.
- Elk exemplaar heeft een eigen plek en toestand (vrij, bezet, kapot, gesaboteerd) en kan instellingen van de soort overschrijven.

**NPC-kaart**
- Elke NPC heeft een kaart: rol, eigenschappen (zoals paniekpersoon), behoeften (koffie, roken, wc), grilligheid, tempo en de gebeurtenissen waaraan hij meedoet. Eigenschappen zijn vrij te combineren.
- Drie lagen: standaard, rol, persoonlijk. De meest specifieke wint. Een leeg veld neemt de waarde van de laag erboven over; dat is iets anders dan 0.
- Elk veld kan ook "willekeurig" zijn, op elke laag. Zo verschilt het kantoor per ronde, en zet je alleen vast wat voor een opdracht telt.
- Behoeften, eigenschappen, grilligheid en tempo zijn een getal van 0 tot 10. Meedoen aan een gebeurtenis is ja of nee.
- Bij behoeften en eigenschappen is 0 nooit of helemaal niet. Wat een getal betekent, bijvoorbeeld hoe vaak iemand koffie haalt, staat per behoefte op één plek.
- Grilligheid is hoeveel hij van zijn instellingen afwijkt: 0 is een klok, 10 is nauwelijks te voorspellen.
- Tempo is hoe snel hij handelingen doet: 0 is een treuzelaar, 5 is normaal, 10 is gehaast. Per handeling kan hij ook een eigen duur krijgen.

**Koppelen**
- De vaste plek is een koppeling aan één exemplaar (bureau, balie, bank) of een ronde langs meerdere (bewaker, schoonmaker, klusjesman). Die stel je in het level in, niet op de kaart. De inrichting bepaalt wat hij daar doet.
- Een behoefte is een koppeling aan een soort: de NPC kiest zelf het dichtstbijzijnde exemplaar dat vrij is en werkt.
- Valt zijn vaste plek weg, dan zoekt hij een vrije plek van dezelfde soort, en anders gaat hij naar de kantine.

**Taken**
- Een taak hoort bij een soort inrichting: prullenbak legen, koffieautomaat reinigen, vloer dweilen, wc schoonmaken, spiegel poetsen, monitoren bekijken.
- De inrichting bepaalt wat er moet gebeuren, hoe lang dat duurt en hoe vaak het nodig is. Elk exemplaar houdt zelf bij of het aan de beurt is.
- Een NPC of rol krijgt een lijst met taken die hij doet. Hij gaat naar het exemplaar dat aan de beurt is. Een nieuwe taak is een invulblad, geen code.

**Dagindeling**
- Een NPC is het grootste deel van de tijd op zijn vaste plek. Die tijd stel je niet in: het is wat overblijft naast behoeften en gebeurtenissen.
- Gebeurtenissen gaan voor behoeften.
- Een medewerker blijft hooguit 2 minuten achter elkaar op zijn vaste plek, zodat de speler nooit langer op zijn doelwit wacht. Dat is een beginwaarde; die stellen we al spelend bij.

### Techniek
- Strikte scheiding tussen alle onderdelen, zodat ze herbruikbaar zijn in elk level. Uitgewerkt in `architectuur.md`.
- Elke NPC is dezelfde persoon met een rol, een persoonlijkheid, een toestand en wat hij weet. Nieuwe rollen zijn een invulblad.

## Open vragen voor Lars
1. Telt een gekochte stap mee voor de toeslag op een compleet plan?
2. Krijg je extra geld voor de doodsoorzaak die het dossier vraagt, of is dat alleen een suggestie?
3. Hoeveel doden mag één plas zeepsop kosten? Nu hooguit één.
4. Op welke lullige manier wordt de consultant zelf weggesaneerd?
5. Hoeveel levels horen er bij rond de €9,99? Ruwe schatting tot nu toe: 15 tot 20.
6. Speel je iets vrij, zoals uitrusting of achievements?

## Ideeën van Lars, nog niet uitgewerkt
- Woekerende kantoorplant die iemand wurgt.
- Schoonmaker die gek wordt en iemand met zijn mop doorsteekt.
- Een dodelijke papercut, iets met een papiersnijder of papier.
- Wapens die krachtiger worden, of je uitrusting kiezen zoals in Hitman.
- Een slot waarin de speler onbedoeld zichzelf uitschakelt, bijvoorbeeld omdat hij denkt dat hij de AI te pakken heeft.

## Voorstellen van Claude, niet besloten
- De missie is een apart onderdeel, los van het level: doelwitten, voorwaarden, moeilijkheid en beloning.
- Een gebeurtenis (vergadering, taart) heeft een eigen kaart met wat, waar, wanneer en hoe lang.
- Opvallend hoge waarden op een NPC-kaart leveren aanwijzingen op voor het dossier.
- De schoonmaker wordt steeds bozer als mensen over zijn natte vloer lopen; de speler kan dat uitlokken.
- Losse vellen en een te harde airco maken samen een papierstorm.
- Combinaties van ongevallen, zoals over zeepsop door het losse raam glijden.
- Het laatste level van elke act heeft het afdelingshoofd als doelwit.
- Later in het spel wijst het dossier meer op gedrag en minder op uiterlijk.
- Meer persoonlijkheden: regelneef, telefoonstaarder, slaper, workaholic.
- Het gebouw zelf is het levelmenu.
- Upgrades voor klembord en potlood als beloning per act. Het klembord als schild.
- Opdrachten met een voorwaarde: tijdens de lunch, zonder getuigen, met een kettingreactie.
- Een werkbon waaruit blijkt waar de klusjesman is. ChatGPT liep bij het spelen vast op het vinden van hem.
- Eerst één act helemaal af, dan pas de rest.
