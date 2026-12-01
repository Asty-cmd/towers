@abstract
class_name ProjectileModifier
extends Resource
## Command pattern (midpoint report, section 1.3). A tower keeps a list of
## modifiers and applies every one of them to the ProjectileStats of each
## projectile it fires (that projectile's own copy). The
## tower never needs to know what a modifier does, so a new shot effect is a
## new subclass here, not a new branch in tower or projectile code.
## Modifiers only change the shot's stats (payload and look); the match still
## applies them to the troops it hits (see Projectile._on_area_entered).
##
## Subclasses extend this script by path so headless test runs, which have no
## editor class cache, can load them.

@abstract func apply(stats: Resource) -> void
