
extends Control

signal buy_tower_requested
signal send_troop_requested
signal cancel_tower_requested

@onready var buy_tower_button = $BuyTowerButton
@onready var send_troop_button = $SendTroopButton
@onready var cancel_tower_button = $CancelTowerButton


func _ready() -> void:
	cancel_tower_button.pressed.connect(_on_cancel_tower_button_pressed)
	cancel_tower_button.hide()


func _on_buy_tower_button_pressed() -> void:
	buy_tower_requested.emit()
	print("Buy tower requested")


func _on_send_troop_button_pressed() -> void:
	send_troop_requested.emit()
	print("Send troop requested")


func _on_cancel_tower_button_pressed() -> void:
	cancel_tower_requested.emit()
	print("Tower placement cancelled")


func update_money(amount: int) -> void:
	$MoneyLabel.text = "$" + str(amount)


func update_enemy_base_health(current_health: int, max_health: int) -> void:
	$EnemyBaseHealthBar.max_value = max_health
	$EnemyBaseHealthBar.value = current_health


func set_action_buttons_visible(is_visible: bool) -> void:
	buy_tower_button.visible = is_visible
	send_troop_button.visible = is_visible
	cancel_tower_button.visible = not is_visible
