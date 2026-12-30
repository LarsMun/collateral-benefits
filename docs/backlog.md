# Backlog

Lars en Claude Desktop bedenken de taken, Claude Code voert ze één voor één uit.

| Nr | Taak | Status |
|---|---|---|
| 001 | Puzzels beoordelen | te spelen |
| 003 | Bestelformulier | wacht op besluit |
| 004 | Gevraagde doodsoorzaak betalen | wacht op besluit |
| 005 | Dezelfde opdracht opnieuw spelen (na 030) | wacht op besluit |
| 008 | Los te starten versie | te spelen |
| 030 | Eigenschappen vrij te combineren (na 032) | wacht op besluit |
| 031 | Koffie: de botten lossen op | klaar om te bouwen |
| 032 | Rustige dagindeling voor het kantoorpersoneel | klaar om te bouwen |
| 033 | Schoonmaker krijgt echte taken | wacht op besluit |
| 034 | Bewaker krijgt echte taken | wacht op besluit |

**Volgende taak:** 031, daarna 032.

**Werkwijze**

1. Lars en Claude Desktop bedenken een taak, zetten hem hier neer en committen hem.
2. Lars zegt in Claude Code alleen het nummer, bijvoorbeeld "Bouw 031". Claude Code doet die ene taak van begin tot eind en geeft een samenvatting.
3. Lars plakt de samenvatting in Claude Desktop en speelt.
4. Goed: Claude Desktop haalt de taak weg (git bewaart hem). Niet goed: de taak wordt aangepast of er komt een nieuwe.

**Een taak is klein:** één ding dat Lars in één keer kan spelen en beoordelen. Is hij groter, dan delen we hem eerst op. Alle keuzes staan erin, zodat Claude Code onderweg niets hoeft te vragen.

**Een taak bevat:** agent, controle (geen, eigen tests, snel of alles), welke bestanden hij raakt, wat de speler merkt, wanneer hij klaar is en wat er niet bij hoort.

**Status:** `wacht op besluit`, `klaar om te bouwen`, `bezig`, `te spelen`. De status staat alleen in deze tabel. Claude Code zet hem op `bezig` en `te spelen`, de rest doet Claude Desktop.

## 001 Puzzels beoordelen

- Agent: geen, dit doet Lars
- Controle: geen
- Raakt: niets

**Waar je op kunt letten**

- Is het spannend met echte getuigen in de buurt?
- Zijn de hints te makkelijk of te vaag?
- Computer: de eigenaar blijft 20 tot 43 seconden weg. Te lang? (`SEARCH_TIME` en `PACE` in `accidents/shared/network/patch_panel.gd`)
- Taart: komt hij 50 seconden na het invoeren van de verjaardag op een goed moment?
- Voetstappen: goed zo, of nog te hard?

Je bevindingen worden nieuwe taken.

## 003 Bestelformulier

- Agent: bouwer
- Controle: snel
- Raakt: core/career.gd, round/office_round.gd, ui/, text/

**Wat de speler merkt**

Met verdiend geld koop je hints of sla je puzzelstappen over.

**Besluiten van Lars die nog nodig zijn**

- Telt een gekochte stap mee voor de toeslag van €500 op een compleet plan? Claude zou zeggen van niet: anders betaalt overslaan zichzelf terug.
- Wat kosten een hint en een stap?
- Bestel je tussen twee opdrachten, of ook tijdens een ronde?

**Hoort er niet bij**

Gereedschap, wapens en omkoping.

## 004 Gevraagde doodsoorzaak betalen

- Agent: bouwer
- Controle: eigen tests: levels, round, dossier
- Raakt: dossier/, round/office_round.gd, text/

**Wat de speler merkt**

Het dossier vraagt om een bepaalde doodsoorzaak. Nu levert die niets extra's op.

**Besluit van Lars dat nog nodig is**

Een bonus voor de gevraagde oorzaak (en hoeveel), of blijft het een suggestie? Bij een suggestie moet de tekst in het dossier dat ook zeggen.

## 005 Dezelfde opdracht opnieuw spelen

- Agent: bouwer
- Controle: eigen tests: levels, round
- Raakt: dossier/assignment.gd, people/staff/, ui/office_hud, core/career.gd

**Wat de speler merkt**

Na een mislukte ronde kun je kiezen: precies dezelfde opdracht nog een keer, of een nieuwe.

**Klaar als**

- "Opnieuw" geeft hetzelfde personeel, dezelfde doelwitten en hetzelfde dossier.
- "Nieuw" geeft een andere opdracht van hetzelfde niveau.
- De keuze staat op het eindscherm. Toets R doet wat hij nu doet.

**Hoort er niet bij**

Dezelfde opdracht herhalen nadat je hem hebt gehaald.

## 008 Los te starten versie

- Agent: bouwer
- Controle: geen tests; zelf starten
- Raakt: export_presets.cfg

**Wat de speler merkt**

Het spel start met een dubbelklik, zonder Godot. Nodig om anderen te laten spelen, en later voor Steam.

**Klaar als**

- Er is een versie voor macOS en een voor Windows, gemaakt met één opdracht die in CLAUDE.md staat.
- Tests, testscènes en documenten zitten er niet in.
- De gemaakte versies komen niet in git.
- De exportsjablonen van Godot downloadt de agent alleen met toestemming van Lars.

**Hoort er niet bij**

Ondertekenen, Steam zelf, een installatieprogramma.

## 030 Eigenschappen vrij te combineren (na 032)

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/, dossier/, tests, docs/architectuur.md

**Waarom**

`StaffProfile.Personality` geeft iemand precies één persoonlijkheid. Op de kaart zijn eigenschappen vrij te combineren, zoals een rokende paniekpersoon. Gevecht, zenuwen, loopsnelheid en dossier lezen dan de kaart, en `Personality` verdwijnt. Werken we uit na 032.

## 031 Koffie: de botten lossen op

- Agent: beeld-en-geluid, daarna nakijker
- Controle: snel
- Raakt: accidents/coffee/, de teksten COFFEE_* en REPORT_COFFEE_* in text/, tests

**Waarom**

Lars (30 december 2026): opzwellen en als een ballon door de kamer vliegen is te overdreven. Ontkalker lost kalk op, dus de botten verdwijnen en het slachtoffer zakt in elkaar als een zak met organen en bloed.

**Wat de speler merkt**

Tot en met de slok, het weglopen en de hik blijft alles zoals nu. Daarna:

1. Hij staat stil. Eén been begeeft het, dan het andere, en hij kijkt verbaasd naar beneden.
2. Zijn armen gaan slap hangen en zijn hoofd zakt weg. Dit duurt samen zo'n 3 tot 4 seconden.
3. Dan klapt de rest ineens in elkaar tot een slappe, platte zak van kleren en huid, met een nat geluid.
4. Eronder groeit langzaam een plas bloed met wat koffie erin.

**Klaar als**

- Het opzwellen, de stoom uit de oren, de ballonvlucht en de fontein aan het eind zijn weg, met hun code, geluiden en tests. Kijk eerst of de taart of het kopieerapparaat er iets van gebruikt.
- Het skelet zakt per bot in, zoals `BloatedLook` het nu per bot laat zwellen. Geen twee keer precies hetzelfde: het eerste been, de richting en het tempo wisselen iets.
- Het werkt op elke plek waar iemand kan staan of zitten, ook vlak bij een muur of achter een bureau, zonder dat hij erdoorheen zakt.
- Het lichaam blijft liggen waar hij instortte, kan worden gevonden, versleept en verstopt, en ziet er ook dan uit als een slappe zak.
- De plas blijft nat, zodat stroom er nog steeds doorheen loopt.
- Het werkt met de automaat, met het klaargezette kopje en met het kopje op iemands bureau. Moment van overlijden, betaling en getuigen blijven gelijk.
- De ongevalsmeldingen passen erbij. In elk geval 5 (alle hoeken van het kantoor) en 6 (opgeblazen gevoel) kloppen niet meer. Schrijf nieuwe in het Engels en Nederlands en leg ze in het verslag aan Lars voor.

**Hoort er niet bij**

De drie stappen van de puzzel en hoe je de koffie saboteert.

## 032 Rustige dagindeling voor het kantoorpersoneel

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/staff/, people/card/, office/ (personeelslijst), tests

**Waarom**

Lars (30 december 2026) vindt het proeflevel met de NPC-kaart een stuk rustiger. Nu krijgen de tien medewerkers in het kantoor hem ook.

**Wat de speler merkt**

In het kantoor zit iedereen het grootste deel van de tijd aan zijn bureau, en je herkent mensen aan wat ze vaak doen.

**Klaar als**

- Elke medewerker met een bureau in het kantoor heeft een kaart die past bij zijn persoonlijkheid: koffieverslaafde, roker, prater, paniekzaaier, of gewoon. Zo blijft het dossier kloppen.
- De persoonlijkheden worden verdeeld zoals nu. De overige getallen op de kaart zijn willekeurig binnen een bereik, zodat ook de gewone mensen onderling verschillen. Dezelfde seed geeft hetzelfde personeel.
- De prater loopt regelmatig naar een collega voor een praatje. Bij spanning zoeken medewerkers elkaar op om te praten, net als nu.
- Is iemands bureau onbruikbaar, dan gaat hij elders staan, net als nu.
- Gemeten over 10 minuten en meerdere seeds: minstens 60% van de tijd aan het bureau, en nooit langer dan 2 minuten achter elkaar.
- Alle zeven puzzels zijn nog uit te spelen. Meld per ongeval in de samenvatting of het door het rustigere tempo merkbaar makkelijker of moeilijker is geworden, vooral de lege kantoortuin bij de bureaustoel en de computer. Pas de puzzels zelf niet aan.

**Hoort er niet bij**

Schoonmaker, bewaker en klusjesman (033, 034). Eigenschappen vrij combineren (030).

## 033 Schoonmaker krijgt echte taken

**Wacht op:** Lars kiest wat hij doet.

**Waarom**

Lars (30 december 2026): de speciale NPC's gedragen zich vreemd en staan onduidelijk in een hoek. Ze moeten echte taken krijgen, die je kunt herkennen en waar je op kunt inspelen.

## 034 Bewaker krijgt echte taken

**Wacht op:** Lars kiest wat hij doet. Zelfde reden als 033.
