@abstract
class_name ProjectileModifier
extends Resource
## Command pattern (midpoint report, section 1.3). A tower keeps a list of
## modifiers and applies every one of them to each projectile it fires. The
## tower never needs to know what a modifier does, so a new shot effect is a
## new subclass here, not a new branch in tower or projectile code.
## Modifiers only change the projectile's payload and look; the match still
## decides what that payload does to a troop (see DuelMatch.apply_hit).
##
## Subclasses extend this script by path so headless test runs, which have no
## editor class cache, can load them.

@abstract func apply(projectile: Node) -> void
