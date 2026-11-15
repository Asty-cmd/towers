# FRONTLINE: DUEL

A player-versus-AI expansion of the team's original Godot prototype. Keep the original gray battlefield, opposing bases, block-shaped troops and towers, and **Buy Tower / Send Troop** purchasing loop. Both combatants spend money on their own defenses and attacking army.

## Play

Open `project.godot` in Godot 4.7.2 and press **F5**. Choose Recruit, Regular, or Veteran difficulty and start a duel. This version runs offline against an AI opponent. Its saved rating is a local progression record, not an online matchmaking rating.

Both sides start with **$500** and **500 base health**. You control the left side; the AI controls the right. Spend the opening **25 seconds** placing towers or purchasing an opening troop queue. Press **Space** or **Ready** to end preparation early.

During battle, both sides earn **$8 per second** before research bonuses. Defeated enemies provide bounties; damaging and destroying opposing towers also earns money. Choose when to fortify your side and when to invest in pressure across the battlefield.

Destroy the enemy base to win. After three battle minutes, sudden death doubles income and reduces each base to at most 150 health. After another minute, the side with more health wins; equal health is a draw. Extended inactivity with no remaining troops or pending deployments can also trigger a ceasefire draw.

## Towers

Choose a tower and press **Buy Tower**, then click an empty grid position in your half. The placement preview snaps to the original two-unit grid: green means valid; red means blocked. Keep the central route open. Building mode remains active while you can afford another tower; **Esc**, right click or **Cancel** ends it.

| Tower | Cost | Role |
| --- | --- | --- |
| Tower | $50 | The original rectangular tower; reliable single-target fire |
| Cannon | $100 | Explosive damage against groups |
| Frost Tower | $80 | Slows an enemy so other towers have more time to attack |
| Longbow | $130 | Long-range, high-damage fire |

Click a friendly tower to inspect its health and combat statistics. Upgrade through three levels, cycle First / Strongest / Nearest target priorities, or sell it for 70% of its total investment. Troops can destroy towers, so support valuable defenses instead of treating them as permanent obstacles.

## Troops

Choose a troop type and a squad size of **1, 3 or 5**, then press **Send Troop**. The price shown is the cost of the entire squad. Purchases during preparation wait in a queue; during battle, the queue deploys units at regular intervals. A maximum of 30 pending deployments and 60 active-plus-pending troops per side keeps battles manageable.

| Troop | Cost per unit | Role |
| --- | --- | --- |
| Troop | $10 | The original cube troop; inexpensive front-line pressure |
| Runner | $18 | Fast movement and attack speed, but low health |
| Guardian | $45 | A durable front line for a mixed attacking army |
| Sapper | $35 | Prioritizes enemy towers and deals triple structure damage |
| Ranger | $30 | Ranged support that benefits from a Guardian ahead of it |

Troops follow the straight route toward the opposing base, fighting opposing troops and nearby structures along the way. The bases provide a modest defensive attack. Regular troops have a 0.55-second purchase cooldown during battle; other types have a 1.2-second cooldown. Switching types allows you to assemble mixed squads.

## Research and abilities

Research lasts for the current match and has three levels. **Economy** adds $3 income per second per level. **Army** adds 15% health and damage per level to newly deployed troops. **Fortify** adds 20% tower health and 10% tower damage per level. Research prices increase after each level.

Both sides can use the same support abilities:

| Ability | Effect | Recharge |
| --- | --- | --- |
| Rally [Q] | Friendly troops move and attack 35% faster for eight seconds | 45 seconds |
| Barrage [W] | Automatically deals 65 damage to an enemy troop cluster near your base | 55 seconds |
| Repair [E] | Restores up to 90 base health and 35 health to every friendly tower | 65 seconds |

Abilities activate during battle or sudden death. Unavailable or recharging abilities are disabled; hover a control for its exact description. Pause freezes both sides, including income, cooldowns and AI decisions. Simulation speed also affects cooldown recharge.

## Controls

| Input | Action |
| --- | --- |
| 1-4 | Select a tower type |
| B | Begin placing the selected tower |
| T | Send the selected troop squad |
| Left click | Place a tower or inspect a friendly tower |
| Right click / Esc | Cancel building or clear selection |
| U | Upgrade the selected tower |
| Delete | Sell the selected tower |
| Q / W / E | Rally / Barrage / Repair |
| Space | End preparation early; pause or resume during battle |
| P | Pause or resume |
| Esc | Pause when there is no active placement or tower selection |
| F | Cycle simulation speed |

Use the top controls for sound, help, pause and the main menu. Restarting begins a fresh match. Local wins, losses, draws and rating are saved on this computer.

## AI opponent

The AI uses the same prices, income, unit statistics, abilities and purchasing rules as you. Difficulty changes decision frequency and strategy. It builds defenses, prepares an opening squad, responds to incoming attacks, invests in research and upgrades, and sends mixed attacks. Sappers can appear when it detects a strong tower defense. There are no free enemy waves or survival-wave victory conditions.

## Project organization

The original scene locations remain under `scenes/`. `game/duel_rules.gd` defines shared prices and statistics, `game/duel_match.gd` coordinates authoritative match rules, and `game/duel_ai.gd` makes purchases through those same rules. `scenes/ui/duel_hud.gd` extends the original HUD controls for both offense and defense.

The proposal and midpoint report guide this expansion. Online multiplayer, friend invitations and public ranking services are future work; this build focuses on the requested offline player-versus-AI match.

## Validation

Run these from the project folder using your Godot executable in place of `godot`:

```text
godot --headless --path . --script res://tests/duel_rules_test.gd
godot --headless --path . --script res://tests/duel_scene_test.gd
```

The rules test covers purchases, combat, economy, fair AI decisions, formation spacing and match endings. The scene test checks the original purchase controls, scene instantiation, placement, pause, restart and an isolated save-file round trip. It leaves the real player profile unchanged.

`godot --path . --script res://tests/duel_visual_capture.gd` optionally renders menu and battle screenshots into the project folder.
