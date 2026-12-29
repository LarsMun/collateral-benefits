# Collateral Benefits

Isometrische puzzelgame in Godot 4.8 (GDScript). Je bent een consultant die
medewerkers een bedrijfsongeval bezorgt. Het ontwerp staat in `docs/ontwerp.md`,
de taken in `docs/backlog.md`. Antwoord Lars in het Nederlands, kort en direct.

## Werkwijze: snelheid eerst

Kies de lichtste vorm die past. Lars speelt zelf en ziet meer dan een test.

| Wijziging | Controle |
|---|---|
| Getal, tekst, geluid, kleur | Alleen importeren. Meteen opleveren. |
| Gedrag in één onderdeel | De tests van dat onderdeel: `tests/run.sh suds_plan suds_accident` |
| Gedeelde code (`core/`, `people/`, `player/`, `office_round.gd`) | De snelle reeks: `tests/run.sh` |
| Mijlpaal: groot onderdeel af, of voor een release | Alles: `tests/run.sh alles` |

- Eerst opleveren, dan pas uitgebreider testen als dat nog nodig is.
- Alleen beeld renderen als het uiterlijk verandert, en dan één keer.
- Documenten bijwerken bij een besluit of mijlpaal, niet bij elke wijziging.
- Niet ongevraagd uitbreiden. Iets gezien? Meld het in één regel.

## Werkwijze: backlog en agents

Taken bedenken Lars en Claude in het gesprek op claude.ai. Hier worden ze uitgevoerd.

1. Vraagt Lars om iets kleins, doe het dan zelf en direct. Geen taak, geen agent.
2. Voor een taak uit de backlog: zet de status op `bezig` in de tabel van `docs/backlog.md` en commit dat. Een agent begint namelijk bij de laatste commit. Alleen jij werkt de status bij, agents niet.
3. Start de agent die in de taak staat (`.claude/agents/`), met het nummer van de taak. Hooguit drie bouwers tegelijk, en nooit twee taken die dezelfde bestanden raken.
4. Voeg de branch van de agent samen met `kantoor`. Botsen `text/*.csv`, houd dan beide blokken; `.translation` maak je opnieuw door te importeren.
5. Laat bij een grote taak of gedeelde code de `nakijker` kijken en draai de controle uit de taak.
6. Zet de status op `te spelen` en vertel Lars in een paar regels hoe hij het uitprobeert. Alleen Lars bepaalt dat iets af is; haal de taak dan uit de backlog.

- Een agent werkt hooguit 20 minuten aan een taak. Is hij dan niet klaar, dan commit hij wat werkt en meldt hij wat er overblijft.
- Een taak met status `wacht op besluit` wordt niet gebouwd.
- Een nieuw idee of een ontwerpkeuze is van Lars. Stel de vraag, besluit niet zelf.
- Pushen alleen als Lars het vraagt.

## Tests

```bash
godot --headless --path . --import   # eerst, na nieuwe bestanden
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- test_accident
```

Op de Mac is `godot` meestal `/Applications/Godot.app/Contents/MacOS/Godot`.
Nieuwe test: `tests/test_<naam>.gd`, `extends TestCase`, functies met `test_`.
Nieuw gedrag krijgt een test. Hoeveel je draait, staat onder Werkwijze.

## Mappen

- `core/`, `components/`: gedeelde bouwstenen. `effects/`, `audio/`, `materials/`: beeld en geluid.
- `people/`, `player/`: personeel en de consultant. `security/witness/`: betrapt worden.
- `office/`: het kantoorlevel, meubels en ongevallen. `dossier/`, `ui/`, `text/`: opdracht, schermen en teksten.
- Het eerste prototype (kamers met pers, kraan en lopende band) is op 29 december 2026 verwijderd; het staat nog in de git-historie tot en met commit `9deb00f`.

## Interfaces

- **Reactive** (`core/reactive.gd`): geeft een voorwerp eigenschappen (`Traits.Type`). Gebruik `add_trait`, `remove_trait`, `has_trait` en het signal `traits_changed`. Stroom loopt vanzelf door alles wat nat is of geleidt.
- **Spill** (`core/spill.tscn`): plas op de vloer. Altijd nat, optioneel glad, dodelijk onder stroom.
- **Sabotage** (`core/sabotage.gd`): wat de speler kan doen. `perform(actor)` en `restore()`.
- **Accident** (`core/accident.gd`): basis voor elk ongeval. `arm()`, `trigger(victim)`, `disarm()`. Vul in een subklasse de `_on_`-functies, `_in_reach` en `_find_victims` in.
- **Person** (`people/person.tscn`): personeel. `walk_to(punt)`, `stop()`, `slip()`, signals `arrived` en `slipped`.
- **CharacterLook** en **Appearance** (`people/look/`): uiterlijk en bewegingen. Gebruik voor een afdeling `Appearance.random_group`, dan lijkt niemand op een ander. Personen doen iets met `person.act(actie)`, `person.face(hoek)` en `person.sit_at(plek, actie)`.
- **Consultant** (`people/consultant.tscn`): de speler.
- **Meubels** (`office/furniture/`): `workstation.tscn` is een complete werkplek; `occupy()` geeft de zitplek. Meshes zijn vooraf gebakken; pas `furniture_meshes.gd` aan en draai `bake_meshes.gd`.
- **Spot** en **OfficeRoom** (`office/`): plekken en ruimtes. `Spot.of_kind(tree, soort)`, `claim`, `release`, `OfficeRoom.at(tree, punt)`.
- **Besturing van personeel**: wie een Person iets laat doen, vraagt eerst `person.take_control(self, voorrang)` (dagritme 0, ongeval 10, schrik 20) en geeft hem terug met `release_control(self)`. Luister naar `control_changed`: ben jij het niet meer, stop dan direct.
- **StaffProfile** (`people/staff_profile.gd`): naam, functie, persoonlijkheid en uiterlijk. `person.profile` en `profile.person` verwijzen naar elkaar.
- **Toetsen**: WASD lopen, `hurry` (Shift) snelwandelen, `interact` (E) saboteren of tegenhouden, `clipboard` (Tab) klembord, `call_out` (Q) iemand aanspreken, `restart` (R).
- **Personeel** (`people/staff/`): `StaffSpawner` zet iedereen neer en stuurt `Events.staff_ready`; `Routine` is het dagritme. `sit_down(plek, actie)` loopt naar een stoel, `sit_at` plaatst direct. Groepen: `staff`, `workstations`, `broken` (kapotte stoel of computer).
- **Assignment**, **Dossier** en **DossierPage** (`dossier/`): de opdracht van de ronde, groep `assignment`. Teksten staan in `text/people.csv` (DOSSIER_).
- **Watcher** (`security/witness/`): betrapt worden. `Watcher.attach_to(person)` kiest zelf `Witness` of `GuardDuty`.
- **Pencil**, **CallOut**, **Notebook** (`player/toolkit/`), **Clipboard** (`ui/clipboard/`) en **OfficeHud** (`ui/office_hud.tscn`: `announce`, `say`, `show_end`).
- **RoomView** en **AccidentView** (`office/view/`): zet er van elk één in een level. Muren in `nav_static` zakken als ze in de weg staan. OfficeRoom-maten lopen tot het midden van de muren.
- **OfficeRound** (`office/office_round.gd`): voegt alles samen tot een ronde. Speelbaar level: `office/play_office.tscn`.
- **Ongevallen** (`office/accidents/`): losse scène als kind van het meubel waar het gebeurt (Workstation, CoffeeMachine, Cake, Copier, LooseWindow, Bucket), met `cause` en `REPORT_<OORZAAK>_n` en `METHOD_<OORZAAK>` voor de melding. `OfficeRound` hangt ze op hun plek. `Spot.user()` geeft wie ergens echt iets doet. Wie uitglijdend (`person.is_slipping()`) in een scherp ongeval belandt, is meteen raak via `strike_now`.
- **Voorwerpen** (`core/items.gd`): `Items.of(iemand)` met `has`, `add`, `remove`. Een Sabotage kan met `needs` een voorwerp eisen.
- **Alles wat de speler stiekem doet is een Sabotage** (subklasse): neerslaan, stelen, wegslepen. Eigen eisen in `can_be_done_by(actor)`, het gevolg in `perform`. Getuigen reageren daar vanzelf op.
- **Uitgeschakeld**: `person.knock_out(seconden)`, `wake()`, `is_unconscious()`, `is_helpless()` (dood of bewusteloos), `is_hidden` (weg, niemand ziet hem). Signals `knocked_out`, `woke_up`.
- **Vrije aanpak**: het spel schrijft het doel voor (kom aan het gereedschap), nooit de methode.
- **AccidentPlan** (`core/accident_plan.gd`, groep `accident_plan`): de drie stappen voor een ongeval, als gegevens (`PlanStep`). Elk ongeval maakt zijn eigen plan, zie `ChairPlan`.
- **Sabotage.blocked_reason(actor)**: wat er nog in de weg staat, komt achter de prompt. Ontbrekende voorwerpen gaan vanzelf.
- **Gathering** (`people/staff/`): mensen ergens laten verzamelen en weer laten gaan. Gebruikt door `Crowd` (samenloop na een ongeval, voorrang 6) en `FireAlarm` (`office/alarm/`, voorrang 7).
- **Teksten** staan nooit in code of scènes maar in `text/*.csv` (codes, Engels, Nederlands). In code: `Texts.one("CODE", {"name": x})`, `Texts.pick("CODE")` voor een willekeurige variant (CODE_1, CODE_2). In een Label of Label3D zet je de code zelf als tekst; Godot vertaalt die. Engels is de standaard. Een nieuwe tekst krijgt altijd beide talen. Vergelijk in code nooit met een zichtbare tekst.
- **Settings** (autoload): taal van de speler. `PauseMenu` (Escape) wisselt hem.
- **Klappen** (`core/blow.gd`): wie raakt maakt een `Blow`; Person en Consultant hebben `receive_blow(blow) -> Blow.Result`. Schade van 100; een gewone klap is 34. `is_heavy` is alleen te ontwijken, niet af te weren.
- **Sporen** (`core/stain.gd`): `Stain` in groep `stains`; `is_suspicious` is waar bij een aanval en onwaar bij een ongeval.
- **Ragdoll**: `look.go_limp(duw, punt)` laat een lichaam met physics vallen, laag 6.
- **Muis**: links tikken is steken, links vasthouden en loslaten is een potlood gooien, rechts is afweren, spatie is wegduiken.
- **Events** (autoload): meldingen voor het hele spel. Getuigen luisteren naar `sabotage_performed`.
- Doodgaan gaat altijd via `Health.take_damage(INF, oorzaak)`.

## Afspraken

- Alles in de code is Engels: namen, commentaar, namen van nodes en bestanden, tests en hun meldingen, en commitberichten. Bestaand Nederlands wordt vertaald met taak 009; vertaal het niet tussendoor. Altijd types. Alleen `docs/` en je antwoorden aan Lars zijn Nederlands.
- Systemen praten via signals en deze interfaces, niet rechtstreeks met elkaar.
- Eén taak per branch. Een `.tscn` heeft één eigenaar tegelijk.
- `office/office_floor.tscn` hoort bij wie het level samenvoegt. Lever een ongeval aan als losse scène.

## Look

- `office/open_office_demo.tscn` is het voorbeeld voor de stijl. Buiten het gebouw is alles zwart, achter ramen alleen een egale gloed.
- Fel rood is voor bloed. Gebruik het nergens anders.

## Valkuilen

- Deeltjes met billboard_mode 3 hebben `billboard_keep_scale` nodig.
- Muren zijn CSG-blokken. Zet ze in de groep `nav_static`, meubilair in `nav_dynamic`, anders lopen mensen er dwars doorheen of helemaal niet.
- Navigatiepunten liggen 0,5 m boven de vloer; `path_height_offset` op de agent vangt dat op.
- Deuropeningen minstens 1,5 m breed.

## Vechten en vallen (actieproef)

- **Fight**, **Fitness**, **Assault** (`player/toolkit/fight/`): vechten van de speler. Andere code vraagt `player.fight.is_busy()`.
- **Fighter**, **Nerves**, **Reinforcements** (`people/fight/`): personeel dat terugvecht, zenuwachtig wordt en versterking haalt.
- Elke klap is een **Blow** en gaat via `receive_blow`. Een lichaam valt met `look.go_limp`; `settled` meldt waar het ligt.
- **Gore** voor zichtbaar bloed, **Stain** voor het spoor dat iemand kan vinden. `Gore.wipe` dweilt.
- **Weapon**, **PickUp** (`player/toolkit/fight/`) en **LooseWeapons** (`office/`): losse voorwerpen als wapen. Een nieuw wapen is een `ThrownItem.Kind` met een mesh, een regel in `Weapon.STATS` en de teksten `METHOD_`, `ACTION_TAKE_` en `REPORT_`.
- `Watcher.knows_culprit`: alleen wie de speler het zag doen, mag hem aanwijzen. Een lichaam of bloed vinden is niet genoeg.

## Opdrachten en geld

- **Career** (`core/career.gd`): welke opdracht het is, hoeveel doelwitten en het saldo. Alleen zolang het spel aanstaat.
- **Assignment**: `targets`, `dossiers`, `remaining()`. Bij `Career.EVERYONE` zijn er geen dossiers en is `dossier` null.
- **OfficeRound**: `earnings()`, `witnesses()`. `is_won` is alle doelwitten weg, `is_over` is vertrokken of dood. **LiftExit** is de uitgang.
- `Watcher.saw_player`: getuige zolang hij leeft; geruststellen wist het.
- `Sabotage.is_innocent()`: handelingen waar niemand op let.

## Kantoor: details

- **Footsteps** (`components/`): stap als een voet neerkomt, geluid per vloer uit `audio/steps/<vloer>_<n>.wav`. Nieuwe ruimte met een andere vloer: regel in `FLOORS`.
- **PatchPanel**, **NetworkLabel** (`office/network/`): werkplek loskoppelen, de eigenaar komt naar de serverruimte. `offline` is de losgekoppelde werkplek; **DeskReturn** brengt hem rechtstreeks terug en laat hem zichzelf inpluggen. Pas dan staat er weer stroom op (`ComputerAccident.is_powered`).
- `Fight.drawn()` is wat hij in zijn hand heeft; `weapon` kan ook in zijn jas zitten (`is_hidden`). Een zichtbaar mes telt voor Watcher als overtreding.
- **FloorMap** tekent uit botsvormen; een nieuwe muur of kast staat er dus vanzelf op.
- Vlakken van verschillend materiaal nooit precies op elkaar leggen, dat flikkert: 3 tot 5 mm verschil is genoeg.

## Puzzels: gedeelde onderdelen
- Alle zeven ongevallen hebben een plan van drie stappen. `PatchPanel.noted` (serverruimte) kiest het slachtoffer bij computer, kopieerapparaat en taart.
- `TakeSupply` (`office/furniture/take_supply.gd`): voorwerp pakken dat vanzelf terugkomt als de speler weg is.
- Wat de speler zichtbaar draagt, hoort in de groep `Cutaway.CARRIED_GROUP`, anders wordt het doorschijnend.
- `SudsPuddle`: rennen zonder bord is dodelijk, met hooguit één dode per plas.

## Testrunner
- Een test faalt ook op een foutmelding van de engine, als hij niets controleert, of als hij losse nodes achterlaat. Bewust losse, gedeelde nodes krijgen `set_meta(&"shared", true)`.
- Laad je een scène zonder hem in het spel te zetten, ruim hem dan op met `free_unused(scene, before)`.
- Vergelijk het aantal geslaagde tests altijd met het aantal functies `test_`.
