class_name ProjectileStats
extends Resource
## What one shot carries. Each projectile has its own copy; the tower fills it
## in and its modifiers edit it.

## The tower that fired the shot (it may be sold before the shot lands).
@export var tower_id := -1
@export var side := -1
## Damage dealt to each troop hit, Fortify research included.
@export var damage := 0.0
@export var speed := 16.0
## Enemy troops within this distance of the impact are hit too (0 = single target).
@export var splash_radius := 0.0
## Fraction the target slows down by (0.45 = 45% slower; 0 = no slow).
@export_range(0.0, 1.0) var slow := 0.0
@export var slow_time := 0.0
@export var color := Color("e8d9a8")
@export var size := 0.22
