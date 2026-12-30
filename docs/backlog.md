# Backlog

Lars en Claude bedenken taken in het gesprek op claude.ai, Claude Code voert ze uit.

| Nr | Taak | Status |
|---|---|---|
| 001 | Puzzels beoordelen | te spelen |
| 003 | Bestelformulier | wacht op besluit |
| 004 | Gevraagde doodsoorzaak betalen | wacht op besluit |
| 005 | Dezelfde opdracht opnieuw spelen | klaar om te bouwen |
| 008 | Los te starten versie | te spelen |
| 015 | Ronde splitsen, met proeflevel als bewijs | te spelen |
| 016 | Instabiele test: koffie vliegt door de muur | klaar om te bouwen |
| 017 | Tests die echt spelen: proeflevel, beker, personeel per seed | te spelen |
| 018 | Opruimen na het splitsen van de ronde | klaar om te bouwen |
| 019 | Laaguitzonderingen wegwerken | te spelen |
| 020 | Meldingen naar het scherm via een signaal, niet via call_group | bezig |
| 021 | Brandmelders op plekken uit het level | klaar om te bouwen |
| 022 | Proeflevel eerlijk speelbaar | bezig |
| 023 | Personeel houdt rekening met een koffiestoring | klaar om te bouwen |
| 024 | Zichtbaar dat de automaat zelf zijn klep opent | klaar om te bouwen |

**Status:** `wacht op besluit`, `klaar om te bouwen`, `bezig`, `te spelen`. De status staat alleen in deze tabel. Is een taak af (dat bepaalt Lars), dan gaan de regel en het stuk hieronder weg; git bewaart ze.

**Wie werkt de status bij:** het hoofdgesprek in Claude Code, niet de agents. Die werken in een eigen kopie, dus wat zij hier opschrijven ziet niemand tot het is samengevoegd.

**Volgorde na 019:** 020, dan 022, 023 en 024 (015 wacht daarop), dan 021 en 018. 020, 021 en 018 klaar vóór het tweede level. 022 mag naast 023; 024 na 023, want beide raken de koffiestoring.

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
- De uitzonderingslijst uit 010 is leeg, of Lars heeft de overgebleven uitzonderingen goedgekeurd. (De 17 van `UPWARD` zijn tijdelijk goedgekeurd; ze worden weggewerkt in 019.)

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

## 017 Tests die echt spelen: proeflevel, beker, personeel per seed

- Agent: testbeheerder
- Controle: eigen tests
- Raakt: tests/test_test_level.gd, tests/test_coffee_plan.gd, tests/test_staff.gd

**Waarom**

Uit het nakijken van 015: een paar tests slaan stappen over en bewijzen daardoor minder dan hun naam zegt.

**Klaar als**

- De doorspeeltest van het proeflevel laat de speler naar de kar, de automaat en de lift lopen en controleert daar de prompt. Hij stopt geen spullen meer direct in de zakken, opent de klep niet via code en roept de lift niet aan op afstand (`tests/test_test_level.gd:83-112`).
- De bekertest laat het slachtoffer drinken en toont dat de dosis van de automaat van herkomst komt (`tests/test_coffee_plan.gd:256-278`).
- Een test legt voor een vaste seed namen, rollen, bureaus en persoonlijkheden van het kantoorpersoneel vast.

**Hoort er niet bij**

Spelcode veranderen. Blijkt iets in het spel niet te werken, dan eerst melden.

## 018 Opruimen na het splitsen van de ronde

- Agent: bouwer
- Controle: snel
- Raakt: round/, office/, people/staff/, people/weapons/thrown_item.gd, world/furniture/workstation.tscn

**Klaar als**

- `OfficeRound` stuurt geen constanten en `report`/`method` meer door; aanroepers wijzen direct naar RoundPay, RoundState of RoundEnd (`round/office_round.gd:7-10, 87-92`).
- Het kantoor is alleen inrichting: `office/floor/wall_decor.gd` staat in `world/`, en `office/play_office.tscn` noemt zijn ongevallen zelf.
- `Room.loose_things` is een lijst van `ThrownItem.Kind`, zodat een tikfout al in de editor opvalt (`people/weapons/thrown_item.gd:65`).
- De vaste plek op het bureau (`round/loose_weapons.gd:12`, `DESK_PLACE`) is een marker in `workstation.tscn`.
- `StaffList.only`, `plus` en `StaffGroup.of` staan in een testhulp, niet in de spelcode.
- Het doelwit opzoeken geeft geen engine-fout als het doelwit al is vrijgegeven (`round/round_setup.gd`, `_current_target() -> Person`).

**Hoort er niet bij**

Gedrag veranderen. De speler merkt niets.

## 019 Laaguitzonderingen wegwerken

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: world/, people/, player/, dossier/, ui/, tests/layer_exceptions.gd

**Waarom**

Er staan nog 17 verwijzingen naar een hogere laag in `tests/layer_exceptions.gd`. Besluit van Lars (30 december 2026): alle 17 wegwerken, geen enkele blijvend goedkeuren. Voor 015 zijn ze tijdelijk goedgekeurd. 019 moet klaar zijn vóór het tweede level.

- Wereld praat direct met mensen (8): brandalarm (2), bezemkast (5), Spot (1).
- Mensen kennen een bepaald ongeval (4): taartpauze kent de taart (3), duizelsterren kennen de uitglijshow van het sop (1).
- Praat direct met opdracht of scherm in plaats van via een signaal (5): verboden gebied, lift, taartpauze, beoordelingsformulier, spraak.

**Klaar als**

- De lijst `UPWARD` in `tests/layer_exceptions.gd` is leeg en alle tests slagen.
- Code gaat liever naar de juiste laag, of praat via een signaal, dan dat er een extra tussenlaag komt.
- Blijkt een uitzondering onevenredig veel werk: stoppen en hem met de reden aan Lars voorleggen.

**Hoort er niet bij**

Gedrag veranderen.

## 020 Meldingen naar het scherm via een signaal, niet via call_group

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/speech.gd, ui/office_hud.gd, de bestanden die `call_group` naar een hogere laag doen, core/ of people/people_events.gd, tests/test_layers.gd

**Waarom**

Uit het nakijken van 019. Spraak en andere code onder de laag Spelregels roepen de HUD aan met `call_group("office_hud", ...)`. Dat is een functieaanroep naar een hogere laag via een groepsnaam; de lagentest ziet het niet. Besluit van Lars (30 december 2026): het wordt een signaal.

Nu doen dit (grep op `call_group`): spraak, roepen, fouilleren, storingsmelding, zenuwen, brandalarm, en in `accidents/` het patchpaneel, het netwerklabel, de printopdracht, de radiatorknop, de koffiestoring, de sopplas, de taartpauze en de verjaardag. Ook `player/consultant.gd` sluit het klembord (`ui/`) via `call_group`.

**Klaar als**

- Wie iets wil melden of laten zeggen, stuurt een signaal; de HUD (en het klembord) luistert.
- De lagentest keurt `call_group` naar een groep van een hogere laag af. `call_group` naar dezelfde of een lagere laag (camera, kamerzicht) mag blijven.
- Er is een test dat de HUD de melding voor verboden gebied maakt.
- Geen extra tussenlaag: het signaal komt in een bestaande autoload in de juiste laag.
- Alle tests slagen.

**Hoort er niet bij**

Gedrag veranderen. De speler merkt niets.

## 021 Brandmelders op plekken uit het level

- Agent: bouwer
- Controle: snel
- Raakt: people/staff/alarm/fire_alarm.gd, office/ (vloerscène), levels/test_level/, tests

**Waarom**

Uit het nakijken van 019. De brandmelders hangen op vaste kantoorcoördinaten (`PLACES` in `people/staff/alarm/fire_alarm.gd`), ook in het proeflevel.

**Klaar als**

- De plek van elke brandmelder komt uit het level zelf, met markers, net als het patchpaneel.
- In het kantoor hangen ze op dezelfde plek als nu. Het proeflevel heeft eigen plekken, of geen brandmelders.
- Er staan geen kantoorcoördinaten meer in `fire_alarm.gd`.

**Hoort er niet bij**

Gedrag van het brandalarm veranderen.

## 022 Proeflevel eerlijk speelbaar

- Agent: bouwer
- Controle: eigen tests: test_level
- Raakt: levels/test_level/, tests/test_test_level.gd

**Waarom**

Lars speelde het proeflevel (30 december 2026): je wordt altijd betrapt bij het bijvullen van de koffieautomaat. Daarom is 015 nog niet goedgekeurd.

**Klaar als**

- Alleen scène en gegevens zijn aangepast, geen code. Bijvoorbeeld een hoge kast of scheidingswand, en een andere plek voor de schoonmaker.
- Gemeten over meerdere seeds heeft er gemiddeld minstens één keer per minuut 5 seconden lang niemand zicht op de automaat.
- De doorspeeltest slaagt met de getuigen aan.

**Hoort er niet bij**

Code van getuigen, personeel of ongeval veranderen. Lukt het niet zonder code, eerst melden.

## 023 Personeel houdt rekening met een koffiestoring

- Agent: bouwer
- Controle: snel
- Raakt: people/staff/ (routine en uitjes), accidents/coffee/coffee_fault.gd, tests

**Klaar als**

Er is een test voor elk van deze vier gevallen, in het kantoor en in het proeflevel:

- Zolang de storing van een koffieautomaat openstaat, haalt niemand daar koffie.
- Wie al onderweg is, kiest iets anders.
- Is er nog een werkende automaat, dan gaan ze daarheen.
- Na afloop van de storing halen ze weer gewoon koffie.

**Hoort er niet bij**

De klusjesman en de puzzel zelf veranderen.

## 024 Zichtbaar dat de automaat zelf zijn klep opent

- Agent: bouwer
- Controle: eigen tests: coffee
- Raakt: accidents/coffee/, text/office.csv

**Wat de speler merkt**

Komt er geen klusjesman, dan opent de automaat zelf zijn klep. Dat laat hij zelf merken met geluid en een tekst bij het apparaat, zodat het niet lijkt of een medewerker het doet.

**Klaar als**

- Geluid en tekst bij de automaat, alleen als er geen klusjesman komt. De tekst staat in het Engels en Nederlands in text/.
- Een test dat de tekst bij zelfbediening verschijnt en anders niet.

**Hoort er niet bij**

Wanneer de automaat zichzelf opent veranderen.
