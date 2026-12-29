# Backlog

Lars en Claude bedenken taken in het gesprek op claude.ai, Claude Code voert ze uit.

| Nr | Taak | Status |
|---|---|---|
| 001 | Puzzels beoordelen | te spelen |
| 003 | Bestelformulier | wacht op besluit |
| 004 | Gevraagde doodsoorzaak betalen | wacht op besluit |
| 005 | Dezelfde opdracht opnieuw spelen | klaar om te bouwen |
| 008 | Los te starten versie | te spelen |
| 010 | Lagen bewaken met een test | klaar om te bouwen |
| 011 | Algemene bouwstenen uit het kantoor halen | klaar om te bouwen |
| 012 | Eén toestand per persoon, speler en personeel los | klaar om te bouwen |
| 013 | Rollen als invulblad | klaar om te bouwen |
| 014 | Ongevallen zoeken zelf hun meubels | klaar om te bouwen |
| 015 | Ronde splitsen, met proeflevel als bewijs | klaar om te bouwen |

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
- Computer: de eigenaar blijft 20 tot 43 seconden weg. Te lang? (`SEARCH_TIME` en `PACE` in `office/network/patch_panel.gd`)
- Taart: komt hij 50 seconden na het invoeren van de verjaardag op een goed moment?
- Voetstappen: goed zo, of nog te hard?

Je bevindingen worden nieuwe taken.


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

## 010 Lagen bewaken met een test

- Agent: bouwer
- Controle: snel
- Raakt: tests/, CLAUDE.md

**Waarom**

Zonder bewaking groeit de kluwen vanzelf terug. Nu verwijzen 152 bestanden direct of via een omweg naar elkaar. Lees `docs/architectuur.md`.

**Klaar als**

- Een test leest alle `.gd` en `.tscn` buiten `tests/`, bepaalt van elk bestand de laag en keurt een verwijzing naar een hogere laag af, met bestand en doel in de melding.
- De test keurt ook vaste paden naar een plek in een level af, zoals `Floor/Rooms/...`.
- Wat nu fout is, staat in een uitzonderingslijst. De test faalt ook als een uitzondering niet meer nodig is, zodat de lijst vanzelf korter wordt.
- In CLAUDE.md staan de regel en een verwijzing naar `docs/architectuur.md`.

**Hoort er niet bij**

Iets oplossen of verplaatsen.

## 011 Algemene bouwstenen uit het kantoor halen

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: bijna elke map; er mag niets naast lopen

**Waarom**

`office/` is nu het level én de gereedschapskist. Daarom verwijzen zelfs `core` en `components` naar het kantoor.

**Klaar als**

- Wat elk level nodig heeft, staat buiten het kantoor, in de laag Wereld: ruimte (`OfficeRoom` wordt `Room`), plek (`Spot`), looproutes, ruimte- en ongevalsbeeld, uitgang, meubels en de bouwers daarvan, brandalarm.
- De mappen volgen de lagen, zodat je aan het pad ziet in welke laag iets zit.
- `core/`, `components/` en `effects/` verwijzen nergens meer naar boven.
- Dit is verplaatsen en hernoemen. De speler merkt niets.

**Hoort er niet bij**

Gedrag veranderen, ongevallen of de ronde ombouwen.

## 012 Eén toestand per persoon, speler en personeel los

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/, player/, security/

**Klaar als**

- Een persoon heeft één toestand op één plek, met een signaal bij verandering. Zintuigen, dagritme, reactie en vechten lezen die en houden zelf niets dubbels bij.
- Wat iemand weet (speler gezien, lichaam gevonden) staat daar los van.
- `Consultant` staat bij de speler. Personeel verwijst niet naar gereedschap van de speler, en andersom.
- Het potlood kent geen ongevallen bij naam. Welke handeling voorgaat, geeft de handeling zelf aan.
- Er is een test voor elke overgang, ook voor iemand die tijdens een gevecht bewusteloos raakt, iemand die bijkomt en een alarm dat stopt.

**Hoort er niet bij**

Nieuw gedrag, rollen.

## 013 Rollen als invulblad

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: people/, en elke plek die nu op `StaffProfile.Job` controleert

**Klaar als**

- Medewerker, schoonmaker, bewaker en klusjesman zijn elk een bestand met: kleding, werkplek en dagindeling, wat hij bij zich heeft, hoe hij reageert, hoe sterk hij is, waar hij mag komen.
- Nergens in de code staat nog "als dit een bewaker is". Code vraagt naar een eigenschap van de rol.
- Persoonlijkheden werken bij elke rol.
- Bewijs: een test voegt een nieuwe rol toe met alleen een invulblad, en die persoon werkt, reageert en kan doodgaan.

**Hoort er niet bij**

Nieuwe rollen in het spel. Die verzint Lars.

## 014 Ongevallen zoeken zelf hun meubels

- Agent: bouwer, daarna nakijker
- Controle: alles
- Raakt: de ongevallen, meubels, de ronde

**Klaar als**

- Er staat geen enkel vast pad naar een plek in een level meer in de code. Het waren er 17.
- Een meubel of voorwerp zegt zelf wat het is; een ongeval en zijn puzzel zoeken op wat ze nodig hebben.
- Ontbreekt er iets in een level, zoals een klusjesman of een serverruimte, dan doet dat ongeval niet mee. Geen foutmelding, geen onoplosbare puzzel op het klembord.
- Staan er twee koffieautomaten, dan werken ze allebei.
- Ongevallen kennen elkaar niet.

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
- De uitzonderingslijst uit 010 is leeg, of Lars heeft de overgebleven uitzonderingen goedgekeurd.

**Hoort er niet bij**

Levelkeuze, een echt tweede level, andere opdrachten.
