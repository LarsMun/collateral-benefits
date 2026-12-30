# Collateral Benefits

Isometric puzzle game in Godot 4.8 (GDScript). You are a consultant who
arranges workplace accidents for employees. The design is in `docs/ontwerp.md`,
the tasks in `docs/backlog.md`. Answer Lars in Dutch, short and direct.

## Way of working: speed first

Choose the lightest form that fits. Lars plays himself and sees more than a test does.

| Change | Check |
|---|---|
| Number, text, sound, colour | Import only. Deliver at once. |
| Behaviour in one component | The tests of that component: `tests/run.sh suds_plan suds_accident` |
| Shared code (`core/`, `world/`, `people/`, `player/`, `round/`) | The quick suite: `tests/run.sh` |
| Milestone: large component done, or before a release | Everything: `tests/run.sh alles` |

- Deliver first, and only then test more extensively if that is still needed.
- Only render images when the appearance changes, and then once.
- Update documents on a decision or milestone, not on every change.
- Do not expand unasked. Noticed something? Report it in one line.

## Way of working: one task at a time

Lars and Claude Desktop come up with the tasks, write them in `docs/backlog.md` and commit them. Here they are carried out. Lars says which one ("Bouw 031"). That one task is done from start to finish, without Lars in between:

1. Set the status to `bezig` in the table of `docs/backlog.md` and commit that. An agent starts from the latest commit.
2. Start the agent named in the task (`.claude/agents/`), with the number of the task. One task at a time, even if others are ready.
3. Have the `nakijker` review it if the task says so or if shared code changed. What he finds within the task is fixed within the task.
4. Merge the branch into `kantoor` and import. If `text/*.csv` conflicts, keep both blocks; recreate `.translation` by importing.
5. Run the check from the task, after merging. Fix what fails because of this task.
6. Set the status to `te spelen`, commit, give the summary below, and stop. Do not start or propose the next task.

**Summary**, in Dutch, at most 15 lines, because Lars pastes it into Claude Desktop:
- **Taak:** number, name and commit.
- **Proberen:** which scene to open, what to do and what he should see. On his Mac: Cmd + R plays the open scene, Cmd + B the office.
- **Zelf gekozen:** values and small choices that were not in the task.
- **Tests:** what was run after merging, and the result.
- **Opgevallen:** bugs and ideas outside the task, one line each. Do not fix them and do not make tasks of them; that happens in Claude Desktop.

**Questions**
- Is a small choice missing? Take the simplest one that is easy to change later, and list it under "Zelf gekozen".
- Stop halfway only if the task contradicts the design, if it cannot be carried out as written, or if something would be lost that git cannot bring back. Then say what is missing in the same summary.
- Never invent new game rules or extras.

**Limits**
- An agent works on a task for at most 20 minutes. If it is not done by then, it commits what works and reports what is left. Do not merge half work that breaks the game; say in the summary what is left.
- A task with status `wacht op besluit` is not built.
- In `docs/backlog.md` you only change the status to `bezig` or `te spelen`. Claude Desktop adds tasks, changes them and removes them once Lars approves.
- If Lars asks for something small here himself, do it directly. No task, no agent.
- Push only when Lars asks.

## Tests

```bash
godot --headless --path . --import   # first, after new files
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn
godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- test_accident
```

On the Mac, `godot` is usually `/Applications/Godot.app/Contents/MacOS/Godot`.
Standalone builds: `tools/export.sh` writes `build/macos/Collateral Benefits.app` and
`build/windows/Collateral Benefits.exe` (ignored by git). Needs the 4.8 export templates.
Presets in `export_presets.cfg` leave out tests, docs, demo scenes and bake scripts.

New test: `tests/test_<name>.gd`, `extends TestCase`, functions starting with `test_`.
New behaviour gets a test. How much you run is listed under Way of working.

## Folders

- The folders follow the six layers of `docs/architectuur.md`; `tests/test_layers.gd` guards them.
- Base: `core/`, `components/` shared building blocks; `effects/`, `audio/`, `materials/` visuals and sound; `text/` texts.
- World: `world/` rooms, spots, navigation, views, furniture, exit and camera.
- `people/`: shared person code (Person, look, blood, weapons, `Speech`) and the staff (`staff/`, `handyman/`, `fight/`); `security/witness/`: getting caught; `player/`: the consultant and his toolkit. Staff and player never refer to each other, only to the shared person code (`tests/test_layers.gd`).
- Accidents: `accidents/`, one folder per accident, plus `heating/`, `network/` and `spill`.
- Rules and screens: `round/`, `dossier/`, `ui/`. Levels: `office/` is the office level only; `levels/test_level/` is a small test level of scenes and data only (two rooms, four people of whom two follow an NPC card, coffee machine, lift), not in the exports. Open `levels/test_level/test_level.tscn` and press F6 to play it; `tests/test_test_level.gd` plays it through.
- A level's floor scene has `world/level_floor.gd` (`LevelFloor`, group `floor`) as its script. `OfficeHud` handles `restart` (R) for every level.
- The first prototype (rooms with press, crane and conveyor belt) was removed on 29 December 2026; it is still in the git history up to and including commit `9deb00f`.

## Interfaces

- **Reactive** (`core/reactive.gd`): gives an object properties (`Traits.Type`). Use `add_trait`, `remove_trait`, `has_trait` and the signal `traits_changed`. Power flows by itself through everything that is wet or conducts.
- **Spill** (`accidents/shared/spill.tscn`): puddle on the floor. Always wet, optionally slippery, lethal when live.
- **Sabotage** (`core/sabotage.gd`): what the player can do. `perform(actor)` and `restore()`.
- **Accident** (`core/accident.gd`): base for every accident. `arm()`, `trigger(victim)`, `disarm()`. In a subclass, fill in the `_on_` functions, `_in_reach` and `_find_victims`.
- **Person** (`people/person.tscn`): staff. `walk_to(point)`, `stop()`, `slip()`, signals `arrived` and `slipped`.
- **CharacterLook** and **Appearance** (`people/look/`): appearance and movements. For a department use `Appearance.random_group`, then nobody looks like anyone else. People do something with `person.act(action)`, `person.face(angle)` and `person.sit_at(place, action)`.
- **Consultant** (`player/consultant.tscn`): the player. Staff only know him as **PlayerBody** (`people/player_body.gd`): `is_active()`, `is_untouchable`, `shows_blade()`, `take_weapon`, `land_item`.
- **Furniture** (`world/furniture/`): `workstation.tscn` is a complete workplace; `occupy()` returns the seat. Meshes are baked in advance; edit `furniture_meshes.gd` and run `bake_meshes.gd`.
- **Spot** and **Room** (`world/`): places and rooms. `Spot.of_kind(tree, kind)`, `claim`, `release`, `Room.at(tree, point)`.
- **Controlling staff**: whoever makes a Person do something first asks `person.take_control(self, priority)` (daily routine 0, accident 10, fright 20) and gives him back with `release_control(self)`. Listen to `control_changed`: if it is no longer you, stop at once.
- **StaffProfile** (`people/staff_profile.gd`): name, role, personality and appearance. `person.profile` and `profile.person` refer to each other.
- **StaffRole** (`people/roles/`): a role is a data file (`employee`, `cleaner`, `guard`, `handyman.tres`, constants in `Roles`): clothing, workplace, outings, routine and watcher script, fight odds, strength. Code asks `profile.role.<property>`, never which role it is. How many of each role a level has is a `StaffList` of `StaffGroup`s (role, count, `at_desks`, `keeps_others`) on `StaffSpawner.staff`; the office has `office/office_staff.tres`.
- **Keys**: WASD walk, `hurry` (Shift) walk briskly, `interact` (E) sabotage or stop someone, `clipboard` (Tab) clipboard, `call_out` (Q) call out to someone, `restart` (R).
- **Staff** (`people/staff/`): `StaffSpawner` places everyone and sends `PeopleEvents.staff_ready`; `Routine` is the daily routine. `sit_down(place, action)` walks to a chair, `sit_at` places directly. Groups: `staff`, `workstations`, `broken` (broken chair or computer). The handyman's chores are the first node in `flicker_lights`, `loose_grates`, `fridges`, `washbasins`; his rest spot is `Spot.Kind.WORKSHOP_BREAK`.
- **Assignment**, **Dossier** and **DossierPage** (`dossier/`): the assignment of the round, group `assignment`. Texts are in `text/people.csv` (DOSSIER_).
- **Watcher** (`security/witness/`): getting caught. `Watcher.attach_to(person)` picks `Witness` or `GuardDuty` itself.
- **Pencil**, **CallOut**, **Notebook** (`player/toolkit/`), **Clipboard** (`ui/clipboard/`) and **OfficeHud** (`ui/office_hud.tscn`: `announce`, `say`, `show_end`). Code below `round/`, `dossier/`, `ui/` never calls the HUD or the clipboard: it sends `Events.announced(text)` or `Events.said(speaker, line, seconds)` (`Speech.say` does that), and `PeopleEvents.player_stopped` closes the clipboard. `tests/test_layers.gd` rejects `call_group` to a group of a higher layer.
- **RoomView** and **AccidentView** (`world/view/`): put one of each in a level. Walls in `nav_static` lower when they are in the way. Room sizes run to the middle of the walls.
- **OfficeRound** (`round/office_round.gd`): the thin entry point a level places; it puts together `RoundSetup` (equips staff, hangs accidents, makes plans, takes down what cannot happen, lift exit), `RoundState` (`is_won`, `is_over`, alarms, time, announcements), `RoundPay` (fees, `earnings()`, `witnesses()`, the bill) and `RoundEnd` (death or lift, end form). Playable level: `office/play_office.tscn`.
- **Accidents** (`accidents/`): separate scene as a child of the furniture where it happens (Workstation, CoffeeMachine, Cake, Copier, LooseWindow, Bucket), with `cause` and `REPORT_<CAUSE>_n` and `METHOD_<CAUSE>` for the report. `RoundSetup` hangs one on every piece of furniture in its group (`coffee_machines`, `copiers`, `cakes`, `cleaning_buckets`, `loose_windows`). Accidents and plans find furniture by group (`cleaning_carts`, `wet_floor_signs`, `key_cabinets`, `guard_consoles`, `lunch_boxes`, `lifts`, level root `floor`), never by path. A plan's `create` returns null when something it needs is missing; then that accident does not take part. `Person.using(spot)` returns who is really doing something somewhere. Whoever ends up in a sharp accident while slipping (`person.is_slipping()`) is hit at once via `strike_now`.
- **Items** (`core/items.gd`): `Items.of(someone)` with `has`, `add`, `remove`. A Sabotage can require an item with `needs`.
- **Everything the player does covertly is a Sabotage** (subclass): knocking out, stealing, dragging away. Own requirements in `can_be_done_by(actor)`, the effect in `perform`. Witnesses react to that by themselves.
- **Taken out**: `person.knock_out(seconds)`, `wake()`, `is_unconscious()`, `is_helpless()` (dead or unconscious), `is_hidden` (gone, nobody sees him). Signals `knocked_out`, `woke_up`.
- **State** (`Person.State`): one state per person: CALM, UNEASY, ALARMED, FIGHTING, UNCONSCIOUS, DEAD; signal `state_changed`. Read `person.state`. A reacting system sets what he feels with `person.feel(self, state)` and `calm_down(self)`; the strongest counts, unconscious and dead come from the Person. What he knows (`Watcher.saw_player`, `knows_culprit`) is no state.
- **Free approach**: the game prescribes the goal (get to the tool), never the method.
- **AccidentPlan** (`core/accident_plan.gd`, group `accident_plan`): the three steps for an accident, as data (`PlanStep`, hint codes via `PlanStep.hints`). Every accident makes its own plan, see `ChairPlan`. One accident folder never refers to another; what more use goes in `accidents/shared/` (`EmptyRoom.is_deserted`, electrocution, `AiPopup`, `SmokePuffs`, network).
- **Sabotage.blocked_reason(actor)**: whatever is still in the way goes after the prompt. Missing items are handled automatically.
- **Gathering** (`people/staff/`): making people gather somewhere and letting them go again. Used by `Crowd` (gathering after an accident, priority 6) and `FireAlarm` (`people/staff/alarm/`, priority 7).
- **Texts** are never in code or scenes but in `text/*.csv` (codes, English, Dutch). In code: `Texts.one("CODE", {"name": x})`, `Texts.pick("CODE")` for a random variant (CODE_1, CODE_2). In a Label or Label3D you set the code itself as the text; Godot translates it. English is the default. A new text always gets both languages. Never compare with a visible text in code.
- **Settings** (autoload): the player's language. `PauseMenu` (Escape) switches it.
- **Blows** (`core/blow.gd`): whoever hits makes a `Blow`; Person and Consultant have `receive_blow(blow) -> Blow.Result`. Damage out of 100; an ordinary blow is 34. `is_heavy` can only be dodged, not parried.
- **Traces** (`core/stain.gd`): `Stain` in group `stains`; `is_suspicious` is true for an attack and false for an accident.
- **Ragdoll**: `look.go_limp(push, point)` makes a body fall with physics, layer 6.
- **Mouse**: tapping left is stabbing, holding and releasing left is throwing a pencil, right is parrying, space is dodging.
- **Events** (autoload, `core/`): sabotage and accidents, and `announced` and `said` for the HUD. Witnesses listen to `sabotage_performed`.
- **PeopleEvents** (autoload, `people/people_events.gd`): persons, player and staff: `person_died`, `person_alarmed`, `person_calmed`, `player_recognised`, `alarm_raised`, `alarm_cleared`, `player_caught`, `player_stopped`, `staff_ready`, `target_chosen`.
- **Sabotage.precedence(actor)** and **is_violent()**: the action says itself whether it goes first for the pencil and whether it counts as an attack.
- Dying always goes through `Health.take_damage(INF, cause)`.

## Agreements

- **Layers** (`docs/architectuur.md`): base, world, people and player, accidents, rules and screens, levels. A file only knows its own layer and the layers below it; upwards only through signals. Below the level layer, no fixed paths into a level (`Floor/Rooms/...`). `tests/test_layers.gd` guards this; its table `LAYER_OF` says which folder is which layer. Existing violations are in `tests/layer_exceptions.gd`, with a reason; that list may only get shorter.

- Everything in the code is English: names, comments, names of nodes and files, tests and their messages, and commit messages. Always types. Only `docs/` and your answers to Lars are Dutch.
- Systems talk through signals and these interfaces, not directly to each other.
- One task per branch. A `.tscn` has one owner at a time.
- `office/office_floor.tscn` belongs to whoever merges the level. Deliver an accident as a separate scene.

## Look

- `office/open_office_demo.tscn` is the example for the style. Outside the building everything is black, behind windows only an even glow.
- Bright red is for blood. Do not use it anywhere else.

## Pitfalls

- Particles with billboard_mode 3 need `billboard_keep_scale`.
- Walls are CSG blocks. Put them in the group `nav_static`, furniture in `nav_dynamic`, otherwise people walk straight through them or not at all.
- Navigation points lie 0.5 m above the floor; `path_height_offset` on the agent compensates for that.
- Doorways at least 1.5 m wide.

## Fighting and falling (action prototype)

- **Fight**, **Fitness**, **Assault** (`player/toolkit/fight/`): the player's fighting. Other code asks `player.fight.is_busy()`.
- **Fighter**, **Nerves**, **Reinforcements** (`people/fight/`): staff who fight back, get nervous and fetch reinforcements.
- Every blow is a **Blow** and goes through `receive_blow`. A body falls with `look.go_limp`; `settled` reports where it lies.
- **Gore** (`people/blood/`) for visible blood, **Stain** for the trace someone can find. `Gore.wipe` mops.
- **Weapon**, **PickUp**, **ThrownItem** (`people/weapons/`) and **LooseWeapons** (`round/`): loose objects as weapons, at the level's `LoosePlace` markers, `screwdriver_places` and the `loose_knives` (cake). A new weapon is a `ThrownItem.Kind` with a mesh, a line in `Weapon.STATS` and the texts `METHOD_`, `ACTION_TAKE_` and `REPORT_`.
- `Watcher.knows_culprit`: only whoever saw the player do it may point him out. Finding a body or blood is not enough.

## Assignments and money

- **Career** (`core/career.gd`): which assignment it is, how many targets and the balance. Only while the game is running.
- **Assignment**: `targets`, `dossiers`, `remaining()`. With `Career.EVERYONE` there are no dossiers and `dossier` is null.
- **OfficeRound**: `earnings()`, `witnesses()`. `is_won` is all targets gone, `is_over` is left or dead. **LiftExit** is the exit.
- `Watcher.saw_player`: a witness as long as he lives; reassuring erases it.
- `Sabotage.is_innocent()`: actions nobody pays attention to.

## Office: details

- **Footsteps** (`people/`): a step when a foot comes down, sound per floor from `audio/steps/<floor>_<n>.wav`. The Room says its floor (`floor_sound`) and what lies loose (`loose_things`, a list of `LooseThing.Kind`, the same enum as `ThrownItem.Kind`).
- **PatchPanel**, **NetworkLabel** (`accidents/shared/network/`): hangs at the level's marker in group `patch_panel_places`; disconnect a workplace, the owner comes to the ServerRoom. `offline` is the disconnected workplace; **DeskReturn** brings him straight back and lets him plug himself in. Only then is there power again (signals `power_changed`, `plugged_in`; `ComputerPlan` passes them to `ComputerAccident.is_powered`).
- `Fight.drawn()` is what he has in his hand; `weapon` can also be in his jacket (`is_hidden`). A visible knife counts as a violation for Watcher.
- **FloorMap** draws from collision shapes; a new wall or cupboard therefore appears on it by itself.
- Never put surfaces of different materials exactly on top of each other, that flickers: 3 to 5 mm apart is enough.

## Puzzles: shared parts
- All seven accidents have a plan of three steps. `PatchPanel.noted` (ServerRoom) picks the victim for the computer, copier and cake.
- `TakeSupply` (`world/furniture/take_supply.gd`): taking an item that comes back by itself once the player is gone.
- Whatever the player visibly carries belongs in the group `Cutaway.CARRIED_GROUP`, otherwise it becomes transparent.
- `SudsPuddle`: running without a sign is lethal, with at most one death per puddle.

## Test runner
- A test also fails on an engine error, if it checks nothing, or if it leaves loose nodes behind. Deliberately loose, shared nodes get `set_meta(&"shared", true)`.
- If you load a scene without putting it in the game, clean it up with `free_unused(scene, before)`.
- Always compare the number of passed tests with the number of `test_` functions.
