class_name ProjectileStats
extends Resource
## What one shot carries: who fired it, what it does on impact and how it
## looks. projectile.tscn holds one of these marked Local To Scene, so every
## instantiated projectile gets its own copy; the firing tower fills in the
## tower-specific values and its ProjectileModifiers edit this copy only.
## The match reads it in DuelMatch.apply_hit().

## The tower that fired the shot (it may be sold before the shot lands).
@export var tower_id := -1
## The side that fired it; troops of the other side are its enemies.
@export var side := -1
## Damage dealt to each troop hit, Fortify research included.
@export var damage := 0.0
## Flight speed in units per second.
@export var speed := 16.0
## Enemy troops within this distance of the impact are hit too (0 = single target).
@export var splash_radius := 0.0
## Fraction the target slows down by (0.45 = 45% slower; 0 = no slow).
@export_range(0.0, 1.0) var slow := 0.0
## How long the slow lasts, in seconds.
@export var slow_time := 0.0
@export var color := Color("e8d9a8")
## Radius of the shot's sphere mesh.
@export var size := 0.22
