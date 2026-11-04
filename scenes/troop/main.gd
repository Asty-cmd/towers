extends Node3D

const TROOP_SCENE = preload("res://scenes/troop/troop.tscn")

var player_money: int = 100

@onready var hud = $CanvasLayer/HUD
@onready var enemy_health_bar = $CanvasLayer/HUD/EnemyBaseHealthBar
@onready var spawn_point = $MockBase

func _ready() -> void:
	enemy_health_bar.max_value = 100
	enemy_health_bar.value = 100

	hud.send_troop_requested.connect(_on_send_troop_requested)
	hud.update_money(player_money)

func _on_send_troop_requested() -> void:
	if player_money < 10:
		print("Not enough money!")
		return

	player_money -= 10
	hud.update_money(player_money)

	var troop = TROOP_SCENE.instantiate()
	add_child(troop)

	troop.global_position = spawn_point.global_position + Vector3(2, 0, 0)

	troop.reached_base.connect(_on_troop_reached_base)

	print("Troop purchased! Money remaining: $", player_money)

func _on_troop_reached_base() -> void:
	enemy_health_bar.value -= 10
	print("Enemy base health: ", enemy_health_bar.value)
