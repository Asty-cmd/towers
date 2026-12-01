# FRONTLINE: DUEL

A player-versus-AI expansion of the team's original Godot prototype. The gray battlefield, opposing bases, block-shaped units, and **Buy Tower / Send Troop** controls remain the foundation. Both combatants spend the same currency on defending their territory and attacking the opposing base.

## Play

Reopen `project.godot` in Godot 4.7.2 and press **F5**. Choose Recruit (200 ELO), Regular (400 ELO), Veteran (600 ELO), Elite (800 ELO), or Master (1000 ELO) from the menu, then start a duel. Difficulty is locked once the game starts. Both sides begin with **$500** and **500 HP**. You control the left territory; the AI controls the right.

Use the opening **25 seconds** to place towers and purchase troops for your opening attack. Press **Space** or **Ready** to end preparation early. During battle, you earn **$8 per second** before research bonuses. Defeated troops pay bounties, and damaging or destroying enemy towers also earns money.

At **10:00 on the battle clock**, sudden death closes tower construction for both sides. You can still upgrade existing towers, buy research, and send troops. Bases take damage from combat, and the fight continues until a base reaches zero HP. Both base bars display remaining and maximum health as numbers.

## Towers

Choose a tower, press **Buy Tower** or **B**, then click an empty position in your half. The outlined cells are your build pads, and the preview snaps to the original two-unit grid: green means valid; red means blocked. Keep the central route clear. Building mode remains active while you can afford another tower. **Esc**, right click, or **Cancel** exits placement.

| Tower | Cost | Role |
| --- | --- | --- |
| Tower | $50 | The original rectangular tower; dependable single-target fire |
| Cannon | $100 | Explosive area damage |
| Frost Tower | $80 | Slows a target for nearby defenses |
| Longbow | $130 | Long-range, high-damage fire |

Each tower opens fire when an enemy troop enters its range sphere. Its shots home in on the target and deal damage when they hit, so a fast target can sometimes be reached a moment later. Cannon shots explode on nearby enemies, and Frost shots slow the troop they hit.

Click a friendly tower to upgrade it through three levels, cycle First / Strongest / Nearest targeting, or sell it for 70% of its total investment. Enemy troops can damage and destroy towers.

## Troops

Choose a troop type with its button or **5-9**, then press **Send Troop** or **T**. Every press purchases **exactly one troop**. There is **no purchase cooldown**: repeat presses send more units as long as you have enough money and deployment capacity.

Each purchased troop appears immediately, including during preparation. Preparation troops stay still until battle starts. There is no troop queue or deployment timer. Each side can have at most 60 active troops.

| Key | Troop | Cost | Role |
| --- | --- | --- | --- |
| 5 | Troop | $10 | The original inexpensive cube fighter |
| 6 | Runner | $18 | Fast movement and attacks, with low health |
| 7 | Guardian | $45 | A durable front line |
| 8 | Sapper | $35 | Prioritizes towers and deals triple structure damage |
| 9 | Ranger | $30 | Ranged support behind the front line |

Troops follow the lane painted on the level in small formations, fighting opposing troops and nearby structures on the way to the base. Bases have a modest defensive attack. The troop selection area displays health and damage information alongside its purchase controls.

## Inspection and pause

Hover over any tower or troop on either side to see its **remaining health, maximum health, and attack damage** in a popup. Hovering leaves the tower-selection text at the bottom left unchanged. Additional attack information appears where applicable. Inspection continues to update when the game is paused.

The **pause icon** (two vertical bars) freezes both armies, income, projectiles, and AI decisions without opening a popup. It changes into a **play triangle** while paused. Press it again, or use **P** or **Space**, to resume.

The **hamburger icon** opens the menu and freezes the match. Sound and How to Play controls are available only in that menu. Tower and troop attacks play sound effects when sound is enabled. Resume returns to the existing match. Restarting begins a fresh duel.

## Research

Research lasts for the current match and has three levels. **Economy** adds $3 income per second per level. **Army** adds 15% health and damage per level to newly deployed troops. **Fortify** adds 20% tower health and 10% tower damage per level. Prices increase with each research level.

## AI opponents

Every opponent makes one decision per game second during preparation and battle. Recruit earns normal income. Regular, Veteran, Elite, and Master earn 2×, 3×, 4×, and 5× income respectively.

| Towers the AI owns | Buy research | Build a tower | Upgrade a tower | Send one troop | Do nothing |
| --- | ---: | ---: | ---: | ---: | ---: |
| 0–4 | 20% | 20% | 10% | 30% | 20% |
| 5 or more | 20% | 10% | 20% | 30% | 20% |

During sudden death, a tower-build roll makes the AI sit out that second, even at the tower limit. The chance of an idle roll rises to 40% with fewer than five towers and 30% with five or more.

Each tower type, troop type, or research category has an equal chance within its own action. For an upgrade, each tower the AI owns has an equal chance. If the chosen action is unaffordable or unavailable, the AI waits until its next decision.

Before sudden death, an AI at the tower limit must already have enough cash for the chosen tower. It then sells the tower with the lowest percentage of health remaining and builds the replacement on a legal tile, which may be somewhere else.

## ELO

New players begin at **200 ELO**. ELO cannot drop below **100**, and it has no upper limit. The menu lists each opponent's ELO and previews your exact ELO after a win or loss before you start. A match uses a K-factor of 32 and accounts for the selected opponent's ELO; an equal-rated win adds 16 points. Wins and losses change ELO by at least one point, except losses at the 100-point floor. Existing saved progress is preserved, and older ratings migrate automatically. This offline build does not connect to online matchmaking or public leaderboards.

## Controls

| Input | Action |
| --- | --- |
| 1-4 | Select a tower type |
| 5-9 | Select a troop type |
| B | Begin placing the selected tower |
| T | Send one selected troop |
| Left click | Place a tower or inspect a unit |
| Hover | Show health and attack information, including while paused |
| Right click / Esc | Cancel placement or clear selection |
| U | Upgrade the selected friendly tower |
| Delete | Sell the selected friendly tower |
| Space | End preparation early; pause or resume during battle |
| P | Pause or resume |
| Esc | Pause when no placement or selection is active |
| F | Cycle simulation speed |

## Project organization

The original scene locations remain under `scenes/`. Shared prices and statistics are in `game/duel_rules.gd`, match rules in `game/duel_match.gd`, and AI purchase decisions in `game/duel_ai.gd`. The controller is `game/duel_main.gd`; the expanded original controls are in `scenes/ui/duel_hud.gd`.

The game follows a Model-View-Controller split:

- **Model.** `game/duel_match.gd` holds the match state and rules.
- **Views.** These are the tower, troop and projectile scenes.
- **Controller.** `game/duel_main.gd` creates the views and passes them the match.

**Board.** The level is a GridMap scene, `levels/duel_01.tscn`, painted with the tiles in `level/tiles.tres`. Its script, `level/board.gd`, works out build pads, the lane and positions. It converts between cells and world positions with the GridMap's `map_to_local` and `local_to_map`. The match receives the board through its constructor, so a new level only needs a new painted scene.

**Towers.** Each tower (`scenes/tower/`) runs itself:

- It senses enemies with a Range `Area3D` sphere.
- It tells friend from foe by the `blue` and `red` groups.
- It fires a projectile (`scenes/projectile/`) that homes in on the target.

When the projectile's area touches a troop's hitbox, it damages that troop's `HealthComponent` directly (`take_damage(damage, stats)`). A troop's HP lives only in that component: the match creates it with the troop and only listens to its signals, crediting the tower named in the shot's `ProjectileStats` and paying the bounty when the troop dies. Melee blows and base shots go through the same `take_damage()`. Splash and slow effects are `ProjectileModifier` commands that `modifier_factory.gd` attaches to each tower; when it fires, they edit the new shot's stats.

## Validation

Run these from the project folder, replacing `godot` with your Godot executable:

```text
godot --headless --path . --script res://tests/duel_rules_test.gd
godot --headless --path . --script res://tests/duel_scene_test.gd
godot --headless --path . --script res://tests/combat_scene_test.gd
```

The rules test covers purchases, combat, economy, the complete AI purchase catalog, formations, the board's pads and lane, projectile hits, targeting and modifiers, and the absence of timed match endings. The combat test runs real physics: towers fire when an enemy enters their range sphere, projectiles deal damage on contact, friendly or distant troops are ignored, pausing freezes combat, and frost and cannon effects apply. The scene test covers purchase controls, hotkeys, paused inspection, numeric health displays, all five ELO choices, win/loss previews matching saved match results, rating boundaries, save migration, and restart. It uses an isolated save file and leaves the real profile unchanged.

For an optional rendered check, run `godot --path . --script res://tests/duel_visual_capture.gd`. It creates menu, battle, and paused-inspection PNGs in the project folder.

## Disclaimer

LLMs and AI like ChatGPT, were used in the making of this project mainly to facilitate all members in the functions and workings of the Godot application. Since the majority of us have never used Godot before, we needed the help from AI to navigate through menus, instantiating meshes, and learning how the game engine mechanics work. The overall logic and architecture of the game was created by the team, however.