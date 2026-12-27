# Collateral Benefits

Isometrische puzzelgame in Godot 4.8 (GDScript). Je bent een consultant die
medewerkers een bedrijfsongeval bezorgt. Ontwerp en takenplan staan in het
Claude-project "Game": `claude/game-design.md` en `claude/takenplan-kantoor.md`.

## Tests

```bash
godot --headless --path . --import   # eerst, na nieuwe bestanden
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- test_accident
```

Op de Mac is `godot` meestal `/Applications/Godot.app/Contents/MacOS/Godot`.
Nieuwe test: `tests/test_<naam>.gd`, `extends TestCase`, functies met `test_`.
Een taak is pas klaar als er een test bij zit en alles slaagt.

## Mappen

- `core/`, `people/`, `office/`, `tests/`: het nieuwe spel.
- `levels/`, `hazards/`, `enemies/`, `security/`, `weapons/`: het eerste prototype. Blijft werken, niet op verder bouwen.
- `components/`, `effects/`, `audio/`, `materials/`, `player/`: gedeeld door beide.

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
- **Events** (autoload): meldingen voor het hele spel. Getuigen luisteren naar `sabotage_performed`.
- Doodgaan gaat altijd via `Health.take_damage(INF, oorzaak)`.

## Afspraken

- Code in het Engels, commentaar en speltekst in het Nederlands. Altijd types.
- Systemen praten via signals en deze interfaces, niet rechtstreeks met elkaar.
- Eén taak per branch. Een `.tscn` heeft één eigenaar tegelijk.
- `office/office_floor.tscn` hoort bij wie het level samenvoegt. Lever een ongeval aan als losse scène.

## Look

- `office/open_office_demo.tscn` is het voorbeeld voor de stijl. Buiten het gebouw is alles zwart, achter ramen alleen een egale gloed.
- Fel rood is voor bloed. Gebruik het nergens anders.

## Valkuilen

- Muren zijn CSG-blokken. Zet ze in de groep `nav_static`, meubilair in `nav_dynamic`, anders lopen mensen er dwars doorheen of helemaal niet.
- Navigatiepunten liggen 0,5 m boven de vloer; `path_height_offset` op de agent vangt dat op.
- Deuropeningen minstens 1,5 m breed.
