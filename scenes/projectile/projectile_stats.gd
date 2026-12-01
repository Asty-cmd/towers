class_name ProjectileStats
extends Resource
## What one shot carries. Each projectile has its own copy; the tower fills it
## in and its modifiers style it.

## The tower that fired the shot (it may be sold before the shot lands).
@export var tower_id := -1
@export var side := -1
## Damage dealt to each troop hit, Fortify research included.
@export var damage := 0.0
@export var speed := 16.0
@export var color := Color("e8d9a8")
@export var size := 0.22
