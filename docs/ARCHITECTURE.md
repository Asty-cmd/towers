# Architecture

This is the editor-first rebuild of FRONTLINE: DUEL. The old game (`game/`, `scenes/`) still runs and is still the main scene. The new code lives beside it. Once the new code plays the same game, the old code gets deleted.

**Status: scaffolding.** Every script, scene and resource exists and loads. Most behaviour is outlined, not written: methods have their final signatures, a doc comment, and a `# TODO` that says which old function to port. Run `grep -rn "TODO" --include=*.gd .` (outside `addons/`) to see what is left.

| Already working | Outlined (TODO bodies) |
|---|---|
| `rules.tres` with every stat, research track and difficulty copied from `game/duel_rules.gd` | Match loop, actions and win check |
| 4 tower, 5 troop and base scenes with stats on the root and components attached | Health damage, targeting search, weapon firing, troop movement |
| `duel_01.tscn` as a painted GridMap with snapped bases, camera and light | `Board.check_build`, `buildable_cells`, `lane_path` |
| Board tile lookups, editor snapping, cell ↔ world conversion | HUD binding and refresh, menu and result text |
| `Match.submit` dispatch and history, phase state machine, inner `Player` economy | AI decisions, player input and picking |
| Tower stat and upgrade math, mover path math, splash target search, ELO | Effects pooling |
| HUD, menu, help and result layouts; UI theme | SQLite queries, migration runner, legacy JSON import, App flow |
| Save store in memory mode | |

## Folder map

About 40 files (not counting `.uid` sidecars).

| Folder | Files | What it is |
|---|---|---|
| `app/` | `app.gd`, `main.tscn` | Composition root: creates the save store, match and menu |
| `core/` | `team.gd`, `elo.gd` | Team ids and the ELO formula |
| `data/` | `game_rules.gd`, `research.gd`, `difficulty.gd`, `rules.tres` | Every tunable number except unit stats, in one file |
| `level/` | `board.gd`, `tiles.tscn`, `tiles.tres` | `Board` (the level's GridMap script) and the tile MeshLibrary with its source scene |
| `levels/` | `duel_01.tscn` | Playable levels |
| `entities/` | `unit.gd`, `effects.gd`, `towers/`, `troops/`, `base/` | `Unit` base class, unit scenes, pooled visual effects |
| `components/` | health, targeting, weapon, mover, `health_bar_3d` | The behaviour every unit is built from |
| `match/` | `match.gd`, `match.tscn`, `ai_player.gd`, `player_controller.gd` | Rules, the AI, and the human's input |
| `ui/` | `hud.*`, `main_menu.*`, `catalog_button.tscn`, `theme.tres` | In-match HUD; menu, help and result panels |
| `persistence/` | `save_store.gd` | SQLite profile and match history, with a memory fallback |

## Layers

Each layer may use only the layers below it. Signals point upward: a lower layer never calls a higher one, it emits a signal and the higher layer listens.

```
App          app/
Presentation ui/  entities/effects.gd  match/player_controller.gd
Match        match/match.gd  match/ai_player.gd
Gameplay     entities/  components/
Board        level/  levels/
Domain       data/  core/
Persistence  persistence/
```

```mermaid
graph TD
  App --> Presentation
  App --> Match
  App --> Persistence
  Presentation --> Match
  Presentation --> Gameplay
  Match --> Gameplay
  Match --> Board
  Board --> Gameplay
  Gameplay --> Domain
  Match --> Domain
  Persistence --> Domain
```

The dependency graph has no cycles (Lecture 7). `GameRules` lists unit scenes as `PackedScene`s, and unit scenes never point back at the rules, so there is no load cycle.

## Units and components

A unit is a scene whose root is a `Unit` (`Tower`, `Troop` or `Base`), with components as children:

```
Tower / Troop / Base (stats on the root: cost, max_health, damage, attack_interval, attack_range, team_materials)
├─ Model                 meshes; ones in the "team_tint" group get the team's material
├─ Muzzle                where shots start
├─ HealthComponent       hit points; emits damaged / died / health_changed
├─ TargetingComponent    target_groups in priority order + First / Strongest / Nearest
├─ WeaponComponent       fires at the target; splash, slow and structure_multiplier fields
├─ MoverComponent        troops only: walks Board.lane_path, keeps spacing, runs out slows
└─ HealthBar3D           view only; listens to HealthComponent
```

- **Stats.** Set on the scene root in the inspector. `Unit.apply_stats()` pushes them, plus research bonuses (and tower level), into the components.
- **Unit ids.** A unit kind's id is its scene file name: `cannon.tscn` is `&"cannon"` (`GameRules.id_of`, `Unit.kind()`). `GameRules.prototype(id)` gives a spare, never-spawned instance for reading stats (HUD buttons, placement ghost).
- **Time.** `Unit.tick(dt)` calls `tick` on each child that has one, in tree order: Targeting, then Weapon, then Mover. Only `Match` calls `Unit.tick`, so pause, game speed and tests all step the same loop.
- **Targeting.** `target_groups` are scene-tree groups (`troops`, `towers`, `bases`). The first group with any enemy in reach wins, so order is priority: troops list `troops, towers, bases`; `sapper.tscn` lists `towers` first.

## The level is a GridMap

A level scene's root is a GridMap with `level/board.gd` (`Board`). GridMap cells only hold a tile id and an orientation, so a tile's meaning comes from its **item name** in `level/tiles.tres`:

| Tile | Meaning |
|---|---|
| `lane` | Troops walk along connected lane tiles from base to base. Nobody builds here. |
| `pad_blue`, `pad_red` | Where Blue / Red may build |
| `ground`, `blocked` | Decoration |

Bases and pre-placed towers are real scenes, added as children of the Board. In the editor `Board` snaps every `Unit` child to the centre of the cell it is over, so they behave like GridMap pieces. The lane path starts at the lane tile under a team's base and ends at the one under the enemy base.

Layout: `cell_size (2, 1, 2)`, `cell_center_y` off, root at `(-1, 0, -1)`. Cell `(x, z)` is then centred on world `(2x, 0, 2z)`.

## How a match runs

1. `App` instances `match/match.tscn`, sets the level and difficulty, and calls `Match.start()`.
2. `Match.start()` instances the level under `Battlefield`, makes both `Match.Player`s, sets up both bases, and takes over any towers placed in the level.
3. `Match._process` calls `advance(delta * speed)`. This splits time into steps of at most `rules.max_tick`. Each `_tick` runs, in order:
   - clock, sudden death and income
   - AI decision
   - prep countdown
   - towers, then troops, then bases
   - removal of dead units, the winner check, and `ticked`
4. **Every change is an action Dictionary** passed to `Match.submit()`, by the HUD (through `PlayerController`) and the AI alike:

   ```gdscript
   {"type": "build", "team": 0, "tower": &"cannon", "cell": Vector2i(-3, 1)}
   {"type": "send", "team": 0, "troop": &"runner"}
   {"type": "upgrade", "team": 0, "unit": 12}   # also "sell", "cycle_target"
   {"type": "research", "team": 0, "research": &"economy"}
   {"type": "skip_prep", "team": 0}
   ```

   `submit` returns `""` on success or the reason it refused. Accepted actions go into `Match.history` with their tick and are announced with `action_done`; refusals emit `action_rejected`.
5. `Match` emits `unit_spawned`, `unit_fired`, `unit_died`, `money_changed`, `message` and `match_ended`. The HUD and effects only listen.
6. On `match_ended`, `App` computes ELO, saves the profile and the match (with its action history) through `SaveStore`, and shows the result panel.

## Editing in the editor

| To change | Open |
|---|---|
| A unit's stats (cost, health, damage, range...) | The unit's scene, `entities/towers/*.tscn` or `entities/troops/*.tscn`: select the root |
| Splash, slow or extra damage against towers | The unit's `WeaponComponent`, under "Special" |
| What a unit attacks, and in what order | The unit's `TargetingComponent`: `target_groups` and `priority` |
| Economy, base health, prep time, limits, ELO, research, difficulties | `data/rules.tres` (expand Research and Difficulties to edit them) |
| Which units are buyable, and their order (hotkeys follow it) | `towers` and `troops` in `data/rules.tres` |
| Team colours | `team_materials` on `tower_base.tscn`, `troop_base.tscn` and `base.tscn` |
| The battlefield | `levels/duel_01.tscn` |
| HUD and menu layout | `ui/hud.tscn`, `ui/main_menu.tscn`, `ui/catalog_button.tscn` |
| UI colours, fonts and button styles | `ui/theme.tres` |
| Key bindings | Project > Project Settings > Input Map |

### Add a tower or troop

1. Right-click `entities/towers/tower_base.tscn` (or `troops/troop_base.tscn`) > **New Inherited Scene**, and save it next to the others. The file name becomes its id.
2. On the root, set `display_name`, `description`, `cost` and the combat stats.
3. Reshape the `Model` children. Keep any mesh that should take the team colour in the `team_tint` group. Move `Muzzle` and `HealthBar3D` to fit.
4. Optional: set specials on `WeaponComponent` and the order of `target_groups` on `TargetingComponent`.
5. Add the scene to `towers` (or `troops`) in `data/rules.tres`. The build panel button and hotkey come from that list.

### Edit a level

Open `levels/duel_01.tscn` and select the root GridMap.

- **Paint tiles** with the GridMap panel. Keep a connected line of `lane` tiles from one base's cell to the other's.
- **Bases.** Move `BaseBlue` and `BaseRed`; they snap to cells. `team` is set on each instance, and the red base is turned 180° on Y.
- **Pre-placed towers.** Drag a tower scene in as a child of the root. It snaps to a cell, and its `team` says who owns it.
- **Camera and light** are ordinary child nodes.
- Turn off `snap_in_editor` on the root to move units freely.

To add a level, duplicate `duel_01.tscn`, set `display_name` on its root, and add it to `levels` on the `Main` node in `app/main.tscn`.

### Change tile looks

`level/tiles.tscn` is the source of `level/tiles.tres`. Each `MeshInstance3D` is one tile, named like the tile; it sits inside a `Slot` node only so the tiles don't overlap in the editor.

1. Edit a tile's mesh, its material (on the mesh itself), or its collision box.
2. **Scene > Export As... > MeshLibrary**, save over `level/tiles.tres`.
3. Tick **Merge With Existing** (keeps item ids, so painted levels keep working) and **Apply MeshInstance Transforms** (keeps the tile's height offset).

### Physics layers

Named in Project Settings > Layer Names > 3D Physics:

| Layer | Name | Contents |
|---|---|---|
| 1 | terrain | Tile collisions |
| 2 | towers | |
| 3 | troops | |
| 4 | bases | |
| 5 | pickable | The `PickArea` on towers |

The mouse ray in `PlayerController` hits layers 1 and 5.

## Patterns and where they come from

| Pattern / idea | Where in the code | Source |
|---|---|---|
| Layered architecture, model–view separation | Folder layers; HUD and effects only read Match state and listen to signals | Lecture 4 |
| Dependencies form a DAG; composition over inheritance | Layer rule above; units are a `Unit` root + component children | Lecture 7 |
| High cohesion, low coupling | One job per component; the HUD talks only to `PlayerController` and `Match` signals | Lecture 2 |
| Observer | Godot signals (`HealthComponent.died`, `Match.unit_fired`, `action_done`...) | Lecture 8, midpoint report |
| Facade | `PlayerController` is the HUD's single entry point into the game | Lecture 8 |
| Dependency injection | `@export` node references set in the inspector, `bind()` / `setup()` calls, App as composition root, no autoloads | Lecture 8, Lecture 12 |
| Simple factory | `GameRules.find_scene` / `prototype`, `Match._spawn_unit` | Lecture 8 |
| Composite | Scene trees: unit → components; HUD → panels → buttons | Lecture 8 |
| Testable code: no globals, seeded RNG, fakes | `AiPlayer.setup(match, seed)`, `Match.rng_seed`, `SaveStore("")` in memory | Lecture 12 |
| Component system, HealthComponent | `components/` | Midpoint report |
| Projectile/troop modifiers | Plain fields on `WeaponComponent`: `splash_radius`, `slow_strength`, `structure_multiplier` | Midpoint report (simplified) |
| Actions as data | Action Dictionaries through `Match.submit`: one path for the HUD and AI, a replay log, the multiplayer seam | Not in the slides; chosen for this design |
| Data-driven design | Stats on scene roots, rules in one `.tres`, levels painted on a GridMap | Not in the slides; chosen for editor-first editing |

> **Naming note.** The midpoint report calls the projectile/troop modifiers a "command pattern" and plans separate modifier classes. Here they are three fields on `WeaponComponent`, which covers splash, slow and structure damage without extra files. Player actions are Dictionaries, not Command objects.

## Multiplayer (planned, not built)

Nothing for multiplayer is in the code yet beyond the action Dictionaries. The plan:

- **Host authority.** The host runs the only real `Match`; clients show replicated state.
- **Sending actions.** A client sends its action Dictionary to the host with `rpc_id(1, ...)`. The host calls `Match.submit` and sends refusals back to the sender. Dictionaries with `Vector2i` and `StringName` values go over RPC as they are.
- **Spawning and sync.** Units spawn under `Battlefield/Units` through a `MultiplayerSpawner`. Unit scenes get a `MultiplayerSynchronizer` for position and health.
- **Results.** Only the host writes to the `SaveStore`.

## Persistence

`persistence/save_store.gd` holds the schema (`SCHEMA`):

- `profiles`
- `matches`: one row per finished match, with its stats.
- `match_actions`: every accepted action with its tick (`var_to_str`). This is the replay and desync log.

With a path it uses the godot-sqlite addon (`user://frontline.db`). With an empty path, or if the file can't be opened, it keeps everything in memory: the test fake and the fallback. On first run `import_legacy_json()` moves the old `user://frontline_duel_profile.json` profile across, including the old `rating` → `elo` rename.

## Testing plan (future work)

Tests are not written yet. GUT is installed (`addons/gut`), configured in `.gutconfig.json`, and run by `.github/workflows/tests.yml`. Planned:

- **`tests/unit/`**: `Tower.stats_at` / `upgrade_cost`, `Research.cost_at`, `Elo.after_result` floors and rounding; `TargetingComponent.score` with equivalence classes (empty, single, tie, out of range); `Match.set_phase` transitions, valid and invalid; `Board.check_build` boundary values (pad edges, lane row, enemy half, occupied cell, tower limit); `MoverComponent.point_at`; `SaveStore` in memory and against a temporary database.
- **`tests/integration/`**: unit scenes fighting (a tower kills a troop, the sapper targets towers first, frost slows); HUD button → action → money and spawned tower; `PlayerController` state transitions; a level with pre-placed towers.
- **`tests/system/`**: a seeded AI-vs-AI match ends with a winner and writes one `matches` row; every `levels/*.tscn` has a lane path between its bases; `app/main.tscn` start → win/lose → restart.

## Old code → new home

| Old | New |
|---|---|
| `game/duel_rules.gd` constants | Unit scene roots + `data/rules.tres` |
| `game/duel_match.gd` | `Match` (with `Match.Player`), components, `Board` |
| `game/duel_ai.gd` | `match/ai_player.gd` |
| `scenes/troop/duel_main.gd` arena building | `levels/duel_01.tscn` |
| `duel_main.gd` input and picking | `PlayerController` (Input Map + physics ray) |
| `duel_main.gd` sounds and the menu's Sound toggle | Dropped: the new game has no sound |
| `duel_main.gd` JSON profile | `SaveStore` |
| `scenes/ui/duel_hud.gd` | `ui/hud.tscn` + `ui/theme.tres` |
| `game/battle_effects.gd` | `entities/effects.gd` (pooled) |
