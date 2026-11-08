
extends Node3D

const TROOP_SCENE = preload("res://scenes/troop/troop.tscn")
const TOWER_SCENE = preload("res://scenes/tower/tower.tscn")

const TOWER_COST: int = 50
const TROOP_COST: int = 10
const TOWER_HEIGHT: float = 3.0
const GRID_SIZE: float = 2.0

const MIN_X: float = -14.0
const MAX_X: float = 14.0
const MIN_Z: float = -6.0
const MAX_Z: float = 6.0

const TOWER_WIDTH: float = 1.0
const TOWER_DEPTH: float = 1.0

var player_money: int = 500

var placing_tower: bool = false
var tower_preview: MeshInstance3D = null
var valid_placement: bool = false

# Stores occupied grid cells
var occupied_cells: Dictionary = {}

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
# GRID OCCUPANCY
# -------------------------

func get_grid_cell(position: Vector3) -> Vector2i:
	var cell_x = roundi(position.x / GRID_SIZE)
	var cell_z = roundi(position.z / GRID_SIZE)

	return Vector2i(cell_x, cell_z)


func is_cell_occupied(position: Vector3) -> bool:
	var cell = get_grid_cell(position)
	return occupied_cells.has(cell)


# -------------------------
# CREATE TOWER PREVIEW
# -------------------------

func create_tower_preview() -> void:
	tower_preview = MeshInstance3D.new()

	var mesh = BoxMesh.new()
	mesh.size = Vector3(TOWER_WIDTH, TOWER_HEIGHT, TOWER_DEPTH)

	tower_preview.mesh = mesh

	# Transparent preview material
	var preview_material = StandardMaterial3D.new()
	preview_material.albedo_color = Color(1.0, 0.0, 0.0, 0.45)
	preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	tower_preview.material_override = preview_material

	add_child(tower_preview)

	valid_placement = false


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

	hud.set_action_buttons_visible(false)

	create_tower_preview()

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

		# Snap mouse position to grid
		var snapped_x = round(hit.x / GRID_SIZE) * GRID_SIZE
		var snapped_z = round(hit.z / GRID_SIZE) * GRID_SIZE

		# Keep the entire tower inside the battlefield
		# while preserving grid alignment
		var half_width = TOWER_WIDTH / 2.0
		var half_depth = TOWER_DEPTH / 2.0

		snapped_x = clampf(snapped_x, MIN_X, MAX_X)
		snapped_z = clampf(snapped_z, MIN_Z, MAX_Z)

		var snapped_position = Vector3(
			snapped_x,
			TOWER_HEIGHT / 2.0,
			snapped_z
		)

		tower_preview.global_position = snapped_position

		# Check whether position is occupied
		valid_placement = not is_cell_occupied(snapped_position)

		# Change preview color
		var material = tower_preview.material_override as StandardMaterial3D

		if valid_placement:
			material.albedo_color = Color(0.0, 1.0, 0.0, 0.45)
		else:
			material.albedo_color = Color(1.0, 0.0, 0.0, 0.45)

	else:
		valid_placement = false


# -------------------------
# PLACING TOWER
# -------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not placing_tower:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:

			if tower_preview == null:
				return

			if not valid_placement:
				print("Cannot place tower here!")
				return

			if player_money < TOWER_COST:
				stop_tower_building()
				return

			# Get grid cell
			var cell = get_grid_cell(tower_preview.global_position)

			if occupied_cells.has(cell):
				print("This grid cell is already occupied!")
				return

			# Register occupied cell
			occupied_cells[cell] = true

			# Create permanent tower from tower scene
			var new_tower = TOWER_SCENE.instantiate() as Node3D
			add_child(new_tower)
			new_tower.global_position = tower_preview.global_position

			# Remove the temporary preview
			tower_preview.queue_free()

			# Spend money
			player_money -= TOWER_COST
			hud.update_money(player_money)

			print("Occupied cell: ", cell)
			print(new_tower.global_position)
			print("Tower placed! Money remaining: $", player_money)

			# Clear the old preview reference
			tower_preview = null
			valid_placement = false

			# Keep building if we can afford another tower
			if player_money >= TOWER_COST:
				create_tower_preview()
				print("Place another tower!")
			else:
				print("Not enough money for another tower!")
				stop_tower_building()


# -------------------------
# STOP TOWER BUILDING
# -------------------------

func stop_tower_building() -> void:
	if tower_preview != null:
		tower_preview.queue_free()
		tower_preview = null

	placing_tower = false
	valid_placement = false

	hud.set_action_buttons_visible(true)


# -------------------------
# CANCEL TOWER PLACEMENT
# -------------------------

func _on_cancel_tower_requested() -> void:
	if not placing_tower:
		return

	stop_tower_building()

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
