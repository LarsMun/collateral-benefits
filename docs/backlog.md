# Backlog

Lars en Claude Desktop bedenken de taken, Claude Code voert ze één voor één uit.

| Nr | Taak | Status |
|---|---|---|
| 001 | Puzzels beoordelen | te spelen |
| 003 | Bestelformulier | wacht op besluit |
| 004 | Gevraagde doodsoorzaak betalen | wacht op besluit |
| 005 | Dezelfde opdracht opnieuw spelen (na 030) | wacht op besluit |
| 008 | Los te starten versie | te spelen |
| 016 | Instabiele test: koffie vliegt door de muur | te spelen |
| 027 | Handelingen als gegevens | te spelen |
| 028 | NPC-kaart met drie lagen | te spelen |
| 029 | Rustige dagindeling, eerst in het proeflevel | te spelen |
| 030 | Kantoor overzetten op de NPC-kaart | wacht op besluit |
| 031 | Koffie: de botten lossen op | klaar om te bouwen |

**Volgende taak:** 031.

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

## 016 Instabiele test: koffie vliegt door de muur

- Agent: testbeheerder
- Controle: eigen tests, en `tests/run.sh all` een paar keer achter elkaar
- Raakt: tests/test_coffee_accident.gd, eventueel tests/run.sh

**Waarom**

`test_coffee_accident.test_does_not_fly_through_a_wall` faalde één keer tijdens `tests/run.sh all`, met de Jolt-melding "exceeded the maximum number of jobs". Los gedraaid slaagt hij.

**Klaar als**

- De oorzaak is gevonden: de test zelf, de belasting door parallel draaien, of het spel.
- De test slaagt betrouwbaar in de volledige suite, zonder dat hij minder controleert.

**Oorzaak (gevonden):** `_drop()` in `accidents/coffee/balloon_flight.gd` draait het lichaam via `interpolate_with`, waardoor de buik een boog maakt tot ~0,6 m buiten de rechte lijn; bij seed 20 en 52 zakt hij door de muur.

**Besluit van Lars (30 december 2026):** de bouwer past `_drop()` aan: de buik gaat in een rechte lijn naar de landingsplek en het lichaam draait daaromheen, zoals `_place`. Controleren dat de landing er nog goed uitziet.

**Hoort er niet bij**

De rest van het koffieongeval veranderen.

## 027 Handelingen als gegevens

- Agent: bouwer
- Controle: snel
- Raakt: people/staff/routine.gd, een nieuwe map met gegevensbestanden, tests

**Waarom**

Eerste stap naar "Levels samenstellen" in `ontwerp.md`. Wat je ergens kunt doen en hoe lang dat duurt, staat nu vast in `ERRANDS` in `routine.gd`.

**Wat de speler merkt**

Niets.

**Klaar als**

- Elke handeling (koffie, lunch, kopiëren, wc, vergadering, raam, roken) is een gegevensbestand: soort plek, duur van minimaal tot maximaal, en de animatie.
- `ERRANDS` is weg uit `routine.gd`. Een nieuwe handeling is een nieuw bestand, geen code.
- Minimaal en maximaal zijn nu gelijk aan de huidige duur, dus een vaste seed geeft hetzelfde gedrag als eerst.
- Eén plek (`Spot`) kan een eigen duur krijgen, die gaat voor die van de soort.
- De lagentest slaagt zonder uitzondering. De wereld kent geen animaties van mensen; de bouwer kiest de map die daarbij past.

**Hoort er niet bij**

Andere duren kiezen. Werken aan het bureau, schoonmaken en bewaken.

## 028 NPC-kaart met drie lagen

- Agent: bouwer, daarna nakijker
- Controle: eigen tests
- Raakt: people/ (nieuwe bestanden), people/roles/staff_role.gd (alleen een veld voor de kaart), tests

**Waarom**

Zie "NPC-kaart" in `ontwerp.md`. Dit is alleen de kaart zelf; er luistert nog niemand naar.

**Wat de speler merkt**

Niets.

**Klaar als**

- Een kaart is een gegevensbestand dat Lars in de Godot-editor invult, met een korte uitleg bij elk veld:
  - behoeften: koffie, roken, wc, pauze;
  - eigenschappen: paniekpersoon, prater;
  - grilligheid en tempo.
- Elk veld is leeg, een getal van 0 tot 10, of willekeurig (met een minimum en maximum). Leeg en 0 zijn duidelijk verschillend in de editor.
- Drie lagen: standaard, rol, persoonlijk. De meest specifieke wint, leeg neemt over van de laag erboven. De standaardkaart heeft geen lege velden.
- Een willekeurig veld geeft bij dezelfde seed dezelfde waarde. Een veld toevoegen verandert de andere waarden niet.
- Tests voor: overnemen, overschrijven, 0 tegenover leeg, willekeurig met seed.

**Hoort er niet bij**

De kaart gebruiken in routines, gevechten of het dossier. Gebeurtenissen (vergadering, taart) en vaste plekken. `StaffProfile.Personality` weghalen.

## 029 Rustige dagindeling, eerst in het proeflevel

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/staff/, levels/test_level/, tests

**Waarom**

Lars (30 december 2026): het personeel loopt te onrustig door elkaar en zit maar heel kort achter het bureau. Nu werkt iedereen 13 seconden en gaat dan weer iets doen. Zie "Dagindeling" in `ontwerp.md`.

**Wat de speler merkt**

In het proeflevel zitten medewerkers het grootste deel van de tijd aan hun bureau, en zie je verschil tussen mensen. Het kantoor blijft precies zoals het is.

**Klaar als**

- Een medewerker met een kaart werkt aan zijn bureau tot een behoefte hem wegroept, en gaat daarna terug. Hoe vaak dat gebeurt volgt uit het getal; die vertaling staat per behoefte op één plek, als gegevens.
- Beginwaarden voor koffie: 0 nooit, 2 ongeveer elke 10 minuten, 5 elke 5 minuten, 8 elke 2 minuten, 10 zodra het kan. De bouwer kiest de rest en meldt die.
- Tussen twee uitstapjes zit hij minstens 45 seconden aan zijn bureau. Na hooguit 2 minuten komt hij van zijn plek, ook als hij geen behoefte heeft: dan loopt hij even naar een vrije plek. Beide getallen zijn instelbaar.
- Grilligheid 0 geeft vaste tussentijden, 10 sterk wisselende. De grenzen hierboven blijven gelden.
- Tempo verkort of verlengt handelingen; 5 is normaal.
- Zonder kaart werkt een medewerker zoals nu. Het kantoor heeft nog geen kaarten.
- Het proeflevel krijgt een tweede bureau met een tweede medewerker, en twee verschillende kaarten: een koffieverslaafde en een rustig type. Alleen scène en gegevens. De eis van 022 blijft gelden: gemiddeld minstens één keer per minuut 5 seconden lang niemand met zicht op de automaat.
- Tests meten over 10 speelminuten en meerdere seeds: het deel van de tijd aan het bureau (minstens 60%), de langste tijd op één plek, en dat de koffieverslaafde vaker koffie haalt dan het rustige type.

**Hoort er niet bij**

Schoonmaker, bewaker en klusjesman; die lopen nog hun oude ronde. Het kantoor.

## 030 Kantoor overzetten op de NPC-kaart

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/, security/, dossier/, office/, tests

**Wacht op:** Lars speelt het proeflevel met 029 en vindt het beter.

**Waarom**

Dan werkt overal één systeem. Deze taak is te groot voor één keer en wordt na het besluit opgedeeld:

- het kantoorpersoneel krijgt kaarten;
- `StaffProfile.Personality` verdwijnt; gevecht, zenuwen, loopsnelheid en dossier lezen de kaart, zodat eigenschappen vrij te combineren zijn;
- een vaste plek of ronde stel je per persoon in het level in, ook voor schoonmaker, bewaker en klusjesman;
- valt iemands plek weg, dan zoekt hij dezelfde soort plek, en anders de kantine;
- medewerkers met een kaart zoeken bij spanning elkaar op om te praten, net als nu (Lars, 30 december 2026; in 029 slaat `_leave_desk` dat over);
- `architectuur.md` bijwerken: rol, persoonlijkheid en kaart.

**Let op:** de puzzels zijn afgestemd op het huidige tempo (hoe lang is de kantoortuin leeg, hoe vaak gaat iemand zitten of koffie halen). Die moeten opnieuw worden gespeeld.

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
