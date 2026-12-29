# Backlog

Lars en Claude bedenken taken in het gesprek op claude.ai, Claude Code voert ze uit.

| Nr | Taak | Status |
|---|---|---|
| 001 | Puzzels beoordelen | te spelen |
| 002 | Opdracht en saldo bewaren | te spelen |
| 003 | Bestelformulier | wacht op besluit |
| 004 | Gevraagde doodsoorzaak betalen | wacht op besluit |
| 005 | Dezelfde opdracht opnieuw spelen | klaar om te bouwen |
| 006 | Trage tests versnellen | klaar om te bouwen |
| 007 | Kantoorronde opsplitsen | klaar om te bouwen |
| 008 | Los te starten versie | klaar om te bouwen |
| 009 | Alles in de code naar het Engels | klaar om te bouwen |

**Status:** `wacht op besluit`, `klaar om te bouwen`, `bezig`, `te spelen`. De status staat alleen in deze tabel. Is een taak af (dat bepaalt Lars), dan gaan de regel en het stuk hieronder weg; git bewaart ze.

**Wie werkt de status bij:** het hoofdgesprek in Claude Code, niet de agents. Die werken in een eigen kopie, dus wat zij hier opschrijven ziet niemand tot het is samengevoegd.

**Tegelijk te bouwen:** 006 met één van de andere. 002, 003, 004, 005 en 007 raken allemaal de ronde of de opdracht: die na elkaar. 007 pas als er een tweede level komt.

009 raakt bijna elk bestand: alleen uitvoeren als er verder niets loopt.

**Een taak bevat:** agent, controle (geen, eigen tests, snel of alles), welke bestanden hij raakt, wat de speler merkt, wanneer hij klaar is en wat er niet bij hoort.

## 001 Puzzels beoordelen

- Agent: geen, dit doet Lars
- Controle: geen
- Raakt: niets

**Waar je op kunt letten**

- Is het spannend met echte getuigen in de buurt?
- Zijn de hints te makkelijk of te vaag?
- Computer: de eigenaar blijft 20 tot 43 seconden weg. Te lang? (`SEARCH_TIME` en `PACE` in `office/network/patch_panel.gd`)
- Taart: komt hij 50 seconden na het invoeren van de verjaardag op een goed moment?
- Voetstappen: goed zo, of nog te hard?

Je bevindingen worden nieuwe taken.

## 002 Opdracht en saldo bewaren

- Agent: bouwer
- Controle: eigen tests, plus levels
- Raakt: core/career.gd, ui/pause_menu.gd, text/menu.csv

**Wat de speler merkt**

Sluit je het spel af, dan ga je de volgende keer verder met dezelfde opdracht en hetzelfde saldo.

**Klaar als**

- Opdrachtnummer en saldo staan na een herstart zoals ze na de laatste voltooide ronde waren.
- Een ronde die je halverwege afbreekt, verandert niets aan het saldo.
- Een kapot of ontbrekend bestand geeft gewoon een nieuw begin, zonder foutmelding.
- In het pauzemenu kun je opnieuw beginnen, met een bevestiging.
- Tests schrijven nooit in het echte bestand van Lars.

**Hoort er niet bij**

Midden in een ronde opslaan, meerdere spelers.

## 003 Bestelformulier

- Agent: bouwer
- Controle: snel
- Raakt: core/career.gd, office/office_round.gd, ui/, text/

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
- Raakt: dossier/, office/office_round.gd, text/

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

## 006 Trage tests versnellen

- Agent: testbeheerder
- Controle: alles
- Raakt: alleen tests/

**Waarom**

De volledige reeks duurde op twee processorkernen bijna 11 minuten. Dertien van de 45 bestanden kosten ruim 80% daarvan: fight_back, handyman, staff_sitting, cake_plan, alarm_crowd, suds_accident, cake_accident, computer_plan, staff, window_accident, copier_accident, coffee_plan en suds_plan.

**Klaar als**

- De volledige reeks duurt hooguit half zo lang op dezelfde computer.
- Er is geen gedrag meer dat eerst wel en nu niet wordt gecontroleerd.

**Hoort er niet bij**

Wijzigingen in het spel.

## 007 Kantoorronde opsplitsen

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: office/office_round.gd, office/accidents/, office/furniture/

**Waarom**

Nodig voor een tweede level. `office_round.gd` doet nu alles: ongevallen ophangen, plannen, getuigen, alarm, betaling en het einde. Ongevallen en plannen verwijzen bovendien met vaste paden naar meubels.

**Klaar als**

- Het opbouwen van de ronde, de afrekening en de stand van de ronde zijn aparte onderdelen.
- Een meubel geeft zelf aan welk ongeval erbij hoort. Er staan geen vaste paden zoals `Floor/Rooms/Kantine/...` meer in de code.
- De speler merkt er niets van.

**Hoort er niet bij**

Een tweede level, nieuwe ongevallen.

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

## 009 Alles in de code naar het Engels

- Agent: bouwer
- Controle: alles
- Raakt: bijna elk bestand

**Waarom**

Voorbereiding op publicatie en op eventuele samenwerking. De speler merkt er niets van.

**In deze volgorde**

1. Eén bouwer hernoemt de ruimtes in de scènes en overal waar ze worden gebruikt: Kantoortuin wordt OpenOffice, Kantine Canteen, Kopieerruimte CopyRoom, Vergaderzaal MeetingRoom, Toiletten Toilets, Serverruimte ServerRoom, Rookbalkon SmokingBalcony, Bewaking Security, Werkplaats Workshop, Gang Corridor. Daarna `tests/run.sh alles`, samenvoegen en vastleggen.
2. Daarna drie bouwers tegelijk, elk met eigen mappen: `office/`, `tests/`, en al het andere (inclusief `CLAUDE.md` en `.claude/agents/`). Zij vertalen commentaar, namen van testfuncties en testmeldingen.

**Klaar als**

- Er staat geen Nederlands meer in `.gd`, `.tscn`, `.gdshader`, `tests/run.sh`, `CLAUDE.md` en `.claude/agents/`.
- Er slagen precies evenveel tests als ervoor.
- `tests/run.sh` leest de uitslag van `tests/run_tests.gd` ("geslaagd", "FOUT"): pas die twee samen aan.
- In stap 2 verandert er geen regel uitvoerbare code, behalve namen en teksten van tests.
- `CLAUDE.md` zegt nog steeds dat Lars Nederlands antwoord krijgt.

**Hoort er niet bij**

De Nederlandse speltekst in `text/*.csv`, alles in `docs/`, code verbeteren onderweg.
