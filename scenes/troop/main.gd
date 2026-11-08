
extends Node3D

const TROOP_SCENE = preload("res://scenes/troop/troop.tscn")

const TOWER_COST: int = 50
const TROOP_COST: int = 10
const TOWER_HEIGHT: float = 3.0
const GRID_SIZE: float = 2.0
const MIN_X: float = -14.0
const MAX_X: float = 14.0
const MIN_Z: float = -6.0
const MAX_Z: float = 6.0

var player_money: int = 100

var placing_tower: bool = false
var tower_preview: MeshInstance3D = null
var valid_placement: bool = false

@onready var hud = $CanvasLayer/HUD
@onready var enemy_health_bar = $CanvasLayer/HUD/EnemyBaseHealthBar
@onready var spawn_point = $MockBase
@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	enemy_health_bar.max_value = 100
	enemy_health_bar.value = 100

	hud.send_troop_requested.connect(_on_send_troop_requested)
	hud.buy_tower_requested.connect(_on_buy_tower_requested)
	hud.cancel_tower_requested.connect(_on_cancel_tower_requested)

	# Allow clicks through empty HUD space.
	# Child buttons remain interactive.
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hud.update_money(player_money)


# -------------------------
# TROOP PURCHASING
# -------------------------

func _on_send_troop_requested() -> void:
	if placing_tower:
		return

	if player_money < TROOP_COST:
		print("Not enough money!")
		return

	player_money -= TROOP_COST
	hud.update_money(player_money)

	var troop = TROOP_SCENE.instantiate()
	add_child(troop)

	troop.global_position = spawn_point.global_position + Vector3(2, 0, 0)

	troop.reached_base.connect(_on_troop_reached_base)

	print("Troop purchased! Money remaining: $", player_money)


func _on_troop_reached_base() -> void:
	enemy_health_bar.value -= 10
	print("Enemy base health: ", enemy_health_bar.value)


# -------------------------
# TOWER PURCHASING
# -------------------------

func _on_buy_tower_requested() -> void:
	if placing_tower:
		return

	if player_money < TOWER_COST:
		print("Not enough money!")
		return

	placing_tower = true
	valid_placement = false

	# Hide normal buttons and show Cancel
	hud.set_action_buttons_visible(false)

	# Create tower preview
	tower_preview = MeshInstance3D.new()

	var mesh = BoxMesh.new()
	mesh.size = Vector3(1.0, TOWER_HEIGHT, 1.0)

	tower_preview.mesh = mesh

	# Transparent red preview
	var preview_material = StandardMaterial3D.new()
	preview_material.albedo_color = Color(1.0, 0.0, 0.0, 0.45)
	preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	tower_preview.material_override = preview_material

	add_child(tower_preview)

	print("Choose where to place your tower!")


# -------------------------
# TOWER MOVEMENT
# -------------------------

func _process(_delta: float) -> void:
	if not placing_tower or tower_preview == null:
		return

	var mouse_position = get_viewport().get_mouse_position()

	var ray_origin = camera.project_ray_origin(mouse_position)
	var ray_direction = camera.project_ray_normal(mouse_position)

	# Ground plane at Y = 0
	var ground_plane = Plane(Vector3.UP, 0.0)

	var hit = ground_plane.intersects_ray(ray_origin, ray_direction)

	if hit != null:
		valid_placement = true

		# Snap mouse position to grid
		var snapped_x = round(hit.x / GRID_SIZE) * GRID_SIZE
		var snapped_z = round(hit.z / GRID_SIZE) * GRID_SIZE
		
		snapped_x = clampf(snapped_x, MIN_X, MAX_X)
		snapped_z = clampf(snapped_z, MIN_Z, MAX_Z)

		tower_preview.global_position = Vector3(
			snapped_x,
			TOWER_HEIGHT / 2.0,
			snapped_z
		)
	else:
		valid_placement = false


# -------------------------
# PLACING TOWER
# -------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not placing_tower:
		return

	# Left click locks tower in place
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:

			if not valid_placement:
				return

			# Permanent tower material
			var final_material = StandardMaterial3D.new()
			final_material.albedo_color = Color(0.0, 0.0, 0.0, 1.0)

			tower_preview.material_override = final_material

			# Spend money
			player_money -= TOWER_COST
			hud.update_money(player_money)

			print(tower_preview.global_position)
			print("Tower placed! Money remaining: $", player_money)

			# Finish placement
			tower_preview = null
			placing_tower = false
			valid_placement = false

			# Restore buttons
			hud.set_action_buttons_visible(true)


# -------------------------
# CANCEL TOWER PLACEMENT
# -------------------------

func _on_cancel_tower_requested() -> void:
	if not placing_tower:
		return

	if tower_preview:
		tower_preview.queue_free()
		tower_preview = null

	placing_tower = false
	valid_placement = false

	# Restore buttons
	hud.set_action_buttons_visible(true)

	print("Tower placement cancelled!")


# -------------------------
# ESCAPE KEY
# -------------------------

func _input(event: InputEvent) -> void:
	if not placing_tower:
		return

	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
			_on_cancel_tower_requested()
