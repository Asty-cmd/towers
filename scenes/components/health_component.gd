class_name HealthComponent
extends Node
## Health that any entity can carry as a child node (composition): it holds
## current and maximum health and announces every change through signals
## (observer), so views such as HealthBar3D react without the owner wiring
## them up by hand.
##
## A troop's HP lives only here. Whatever hurts a troop (a projectile, another
## troop's blow, a base shot) calls take_damage() with its `source`; the match
## listens to `died` to remove the troop and pay the bounty to the source's
## side. Towers still copy their HP in from the match with
## set_health().

## Emitted whenever health or max_health changes.
signal health_changed(health: float, max_health: float)
## Emitted when health goes down, with the amount lost and what caused it
## (null when the change came from set_health()).
signal damaged(amount: float, source: Variant)
## Emitted when health goes up, with the amount gained.
signal healed(amount: float)
## Emitted once, when health first reaches zero, with what dealt the final blow.
signal died(source: Variant)

@export var max_health := 100.0
@export var health := 100.0

var _dead := false

## True once health has reached zero.
func is_dead() -> bool:
	return _dead

## Current health as a fraction of max_health, from 0 to 1.
func ratio() -> float:
	return clampf(health / maxf(max_health, 0.001), 0.0, 1.0)

## Starts over at `value` out of `maximum` (a newly spawned entity, or a tower
## changing level): emits only health_changed, never damaged or healed.
func reset(value: float, maximum: float) -> void:
	max_health = maxf(maximum, 0.001)
	health = clampf(value, 0.0, max_health)
	_dead = health <= 0.0
	health_changed.emit(health, max_health)

## Sets both values at once (the duel mirrors its match record through this)
## and emits the signals that describe the change. Health is clamped to
## [0, max_health]; nothing is emitted when nothing changed.
func set_health(value: float, maximum: float = max_health) -> void:
	_change(value, maximum, null)

## Lowers health by `amount`. `source` is whatever dealt it (passed on with
## the damaged and died signals); a dead component takes no more damage.
func take_damage(amount: float, source: Variant = null) -> void:
	if amount > 0.0 and not _dead: _change(health - amount, max_health, source)

func heal(amount: float) -> void:
	if amount > 0.0: _change(health + amount, max_health, null)

func _change(value: float, maximum: float, source: Variant) -> void:
	maximum = maxf(maximum, 0.001)
	value = clampf(value, 0.0, maximum)
	if is_equal_approx(value, health) and is_equal_approx(maximum, max_health):
		return
	var change := value - health
	health = value
	max_health = maximum
	health_changed.emit(health, max_health)
	if change < 0.0 and not is_zero_approx(change): damaged.emit(-change, source)
	elif change > 0.0 and not is_zero_approx(change): healed.emit(change)
	if health <= 0.0 and not _dead:
		_dead = true
		died.emit(source)
	elif health > 0.0:
		_dead = false
