@abstract
class_name ProjectileModifier
extends Resource
## Changes the ProjectileStats of each shot a tower fires; one subclass per
## shot effect.
##
## Subclasses extend this script by path so headless test runs, which have no
## editor class cache, can load them.

@abstract func apply(stats: Resource) -> void
