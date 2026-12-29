# Backlog

Lars en Claude bedenken taken in het gesprek op claude.ai, Claude Code voert ze uit.

| Nr | Taak | Status |
|---|---|---|
| 001 | Puzzels beoordelen | te spelen |
| 003 | Bestelformulier | wacht op besluit |
| 004 | Gevraagde doodsoorzaak betalen | wacht op besluit |
| 005 | Dezelfde opdracht opnieuw spelen | klaar om te bouwen |
| 008 | Los te starten versie | te spelen |
| 014 | Ongevallen zoeken zelf hun meubels | te spelen |
| 015 | Ronde splitsen, met proeflevel als bewijs | klaar om te bouwen |
| 016 | Instabiele test: koffie vliegt door de muur | klaar om te bouwen |

**Status:** `wacht op besluit`, `klaar om te bouwen`, `bezig`, `te spelen`. De status staat alleen in deze tabel. Is een taak af (dat bepaalt Lars), dan gaan de regel en het stuk hieronder weg; git bewaart ze.

**Wie werkt de status bij:** het hoofdgesprek in Claude Code, niet de agents. Die werken in een eigen kopie, dus wat zij hier opschrijven ziet niemand tot het is samengevoegd.

**Tegelijk te bouwen:** niets naast 010 tot en met 015. Die gaan op volgorde, één voor één, vóór 003, 004 en 005. Speel tussendoor een rondje: het spel mag in geen enkele stap veranderen.

**Een taak bevat:** agent, controle (geen, eigen tests, snel of alles), welke bestanden hij raakt, wat de speler merkt, wanneer hij klaar is en wat er niet bij hoort.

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

## 014 Ongevallen zoeken zelf hun meubels

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: de ongevallen, meubels, de ronde

**Klaar als**

- Er staat geen enkel vast pad naar een plek in een level meer in de code. Het waren er 17.
- Een meubel of voorwerp zegt zelf wat het is; een ongeval en zijn puzzel zoeken op wat ze nodig hebben.
- Ontbreekt er iets in een level, zoals een klusjesman of een serverruimte, dan doet dat ongeval niet mee. Geen foutmelding, geen onoplosbare puzzel op het klembord.
- Staan er twee koffieautomaten, dan werken ze allebei.
- Ongevallen kennen elkaar niet. De lagentest keurt af dat een ongeval naar een ander ongeval verwijst; `accidents/shared/` mag iedereen gebruiken.

**Hoort er niet bij**

Nieuwe ongevallen, andere puzzelstappen.

## 015 Ronde splitsen, met proeflevel als bewijs

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: de ronde, opdracht, betaling, schermen, het kantoorlevel

**Klaar als**

- Opbouwen van een level, stand van de ronde, betaling en einde zijn aparte onderdelen in de laag Spelregels.
- Het kantoor is alleen nog inrichting: scène, personeel, welke ongevallen, welke opdracht.
- Er is een proeflevel: twee ruimtes, drie mensen, een stoel, een koffieautomaat en een lift. Het is van begin tot eind speelbaar en bevat geen eigen code. Het zit niet in de losse versie.
- Hoeveel mensen van welke rol er zijn, staat in het level en niet in de spawner.
- Een beker blijft horen bij de automaat waar hij vandaan komt.
- `office/loose_weapons.gd` en het patchpaneel gebruiken geen vaste paden of coördinaten meer.
- De klusjes en rustplek van de klusjesman (`handyman_routine.gd`), het vloergeluid per kamer (`footsteps.gd`) en wat er per kamer los ligt (`thrown_item.gd`) zoeken niet meer op kamernaam. Hun uitzonderingen onder `FOREIGN_NAMES` zijn weg.
- De lagentest laat geen namen van bouwstenen meer door (zoals Chair, Body): alleen namen uit de eigen scène mogen. Wat dan opvalt, zoals ongevallen die in hun meubel op naam zoeken (Mop, Lid, Seat), is opgelost.
- De uitzonderingslijst uit 010 is leeg, of Lars heeft de overgebleven uitzonderingen goedgekeurd.

**Hoort er niet bij**

Levelkeuze, een echt tweede level, andere opdrachten.

## 016 Instabiele test: koffie vliegt door de muur

- Agent: testbeheerder
- Controle: eigen tests, en `tests/run.sh all` een paar keer achter elkaar
- Raakt: tests/test_coffee_accident.gd, eventueel tests/run.sh

**Waarom**

`test_coffee_accident.test_does_not_fly_through_a_wall` faalde één keer tijdens `tests/run.sh all`, met de Jolt-melding "exceeded the maximum number of jobs". Los gedraaid slaagt hij.

**Klaar als**

- De oorzaak is gevonden: de test zelf, de belasting door parallel draaien, of het spel.
- De test slaagt betrouwbaar in de volledige suite, zonder dat hij minder controleert.

**Hoort er niet bij**

Het koffieongeval zelf veranderen, tenzij de oorzaak daar ligt; meld dat dan eerst.
