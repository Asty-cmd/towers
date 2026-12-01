@abstract
class_name ProjectileModifier
extends Resource
## One shot effect, such as splash or slow. Every projectile a tower fires
## carries that tower's modifiers: style() runs at launch and on_hit() on impact.
##
## Subclasses extend this script by path so headless test runs, which have no
## editor class cache, can load them.

## Sets how the shot looks.
@abstract func style(stats: Resource) -> void

## The effect on impact; the projectile deals its own damage to `troop`.
@abstract func on_hit(projectile: Node3D, troop: Node3D) -> void
