extends Node3D

## Main Game Manager
## Handles game state, mode switching, shop system, currency
## Supports multiplayer with dynamic plane spawning

enum GameMode { FLYING, WALKING, CRASHED, SHOPPING, LOBBY }

var current_mode: GameMode = GameMode.FLYING
var explosion_scene: PackedScene

# Multiplayer
var is_multiplayer: bool = false
var multiplayer_plane_scene: PackedScene
var player_planes: Dictionary = {}  # peer_id -> plane node
var local_plane: CharacterBody3D = null
var network_manager: Node = null
var lobby_ui: Control = null

# Spawn points for multiplayer (spread around runway)
var spawn_points: Array[Vector3] = [
	Vector3(0, 5, 0),
	Vector3(15, 5, 0),
	Vector3(-15, 5, 0),
	Vector3(30, 5, 0),
	Vector3(-30, 5, 0),
	Vector3(0, 5, 20),
	Vector3(15, 5, 20),
	Vector3(-15, 5, 20),
]

# Shop system components
var plane_data: Node
var save_manager: Node
var shop_manager: Node

# Currency earning
var flight_time_counter: float = 0.0
const CURRENCY_PER_SECOND: int = 5
const CURRENCY_PER_RING: int = 100
const CURRENCY_WATER_LANDING: int = 50

# Scoring system
var current_score: int = 0
var rings_collected: int = 0
var session_high_score: int = 0
const POINTS_PER_RING: int = 100
const POINTS_SPEED_BONUS: int = 50  # Bonus for flying fast through rings

# Shop building detection
var player_in_shop_area: bool = false

@onready var plane: CharacterBody3D = $Plane
@onready var player: CharacterBody3D = $Player
@onready var plane_camera: Camera3D = $Plane/CameraPivot/Camera3D
@onready var restart_timer: Timer = $RestartTimer
@onready var shop_ui: Control = $UI/ShopUI
@onready var currency_label: Label = $UI/HUD/CurrencyLabel
@onready var score_label: Label = $UI/HUD/ScoreLabel
@onready var terrain: Node3D = $Ground

func _ready() -> void:
	# Load explosion scene
	explosion_scene = load("res://scenes/explosion.tscn")

	# Load multiplayer plane scene
	multiplayer_plane_scene = load("res://scenes/multiplayer_plane.tscn")

	# Get network manager autoload
	network_manager = get_node_or_null("/root/NetworkManager")
	if network_manager:
		network_manager.player_connected.connect(_on_player_connected)
		network_manager.player_disconnected.connect(_on_player_disconnected)

	# Initialize shop system
	setup_shop_system()

	# Connect plane crash signal (for single player mode)
	if plane:
		plane.crashed.connect(_on_plane_crashed)
		local_plane = plane

	print("Flight Game 3D - Ready for takeoff!")
	print("Controls:")
	print("  W/S: Pitch (nose down/up)")
	print("  A/D: Roll (bank left/right)")
	print("  Arrow keys: Fine control")
	print("  Shift: Increase throttle")
	print("  Space: Decrease throttle")
	print("  E: Exit/Enter plane (or open shop in building)")
	print("  Q: Toggle engine")
	print("  M: Multiplayer menu")
	print("  ESC: Restart")
	print("  Don't crash!")

	# Start in walking mode (plane is on runway)
	set_mode(GameMode.WALKING)

	# Apply selected plane on start
	apply_selected_plane()

func setup_shop_system() -> void:
	# Create and add plane_data
	plane_data = Node.new()
	plane_data.set_script(load("res://scripts/plane_data.gd"))
	plane_data.name = "PlaneData"
	add_child(plane_data)

	# Create and add save_manager
	save_manager = Node.new()
	save_manager.set_script(load("res://scripts/save_manager.gd"))
	save_manager.name = "SaveManager"
	add_child(save_manager)

	# Create and add shop_manager
	shop_manager = Node.new()
	shop_manager.set_script(load("res://scripts/shop_manager.gd"))
	shop_manager.name = "ShopManager"
	add_child(shop_manager)

	# Wait a frame for everything to initialize
	await get_tree().process_frame

	# Initialize shop manager
	shop_manager.initialize(plane_data, save_manager)

	# Connect signals
	shop_manager.shop_opened.connect(_on_shop_opened)
	shop_manager.shop_closed.connect(_on_shop_closed)
	shop_manager.currency_changed.connect(_on_currency_changed)
	shop_manager.plane_selected.connect(_on_plane_selected)

	# Update currency and score displays
	update_currency_display()
	update_score_display()

func _process(delta: float) -> void:
	# Check for restart
	if Input.is_action_just_pressed("ui_cancel"):
		if current_mode == GameMode.SHOPPING:
			close_shop()
		elif current_mode == GameMode.LOBBY:
			close_multiplayer_menu()
		else:
			restart_game()
		return

	# Handle M key for multiplayer menu
	if Input.is_action_just_pressed("multiplayer_menu"):
		if current_mode == GameMode.LOBBY:
			close_multiplayer_menu()
		else:
			open_multiplayer_menu()
		return

	# Handle shop UI close with E when shopping
	if current_mode == GameMode.SHOPPING:
		if Input.is_action_just_pressed("toggle_mode"):
			close_shop()
		return

	# Don't process other input when in lobby
	if current_mode == GameMode.LOBBY:
		return

	# Check for mode switch / shop open (only if not crashed)
	if Input.is_action_just_pressed("toggle_mode") and current_mode != GameMode.CRASHED:
		if current_mode == GameMode.WALKING and player_in_shop_area:
			# Open shop instead of entering plane
			open_shop()
		else:
			toggle_mode()

	# Award currency for flight time
	var active_plane = local_plane if local_plane else plane
	if current_mode == GameMode.FLYING and active_plane and not active_plane.is_crashed:
		flight_time_counter += delta
		if flight_time_counter >= 1.0:
			flight_time_counter -= 1.0
			if shop_manager:
				shop_manager.add_currency(CURRENCY_PER_SECOND)
				update_currency_display()

func _on_plane_crashed() -> void:
	if current_mode == GameMode.CRASHED:
		return

	# Check for high score before crash
	check_and_save_high_score()

	print("CRASH! Restarting in 3 seconds...")
	current_mode = GameMode.CRASHED

	# Spawn explosion at plane position
	spawn_explosion(plane.global_position)

	# Hide the plane
	plane.visible = false

	# Start restart timer
	restart_timer.start()

func check_and_save_high_score() -> void:
	if save_manager and current_score > 0:
		if save_manager.update_high_score(current_score):
			print("NEW HIGH SCORE: %d!" % current_score)
		# Also track total rings collected
		if rings_collected > 0:
			save_manager.add_rings_collected(rings_collected)

func spawn_explosion(pos: Vector3) -> void:
	if explosion_scene:
		var explosion = explosion_scene.instantiate()
		add_child(explosion)
		explosion.global_position = pos

func _on_restart_timer_timeout() -> void:
	restart_game()

func toggle_mode() -> void:
	if current_mode == GameMode.FLYING:
		exit_plane()
	elif current_mode == GameMode.WALKING:
		enter_plane()

func exit_plane() -> void:
	if current_mode != GameMode.FLYING:
		return

	# Position player next to the plane
	var exit_pos = plane.global_position + Vector3(5, 0, 0)  # Offset to the side

	# Get terrain height at exit position
	var terrain_height = 1.0
	if terrain and terrain.has_method("get_height_at_position"):
		terrain_height = terrain.get_height_at_position(exit_pos)

	# Check if plane is in the air (more than 15m above terrain)
	var plane_height = plane.global_position.y
	var plane_terrain_height = terrain_height
	if terrain and terrain.has_method("get_height_at_position"):
		plane_terrain_height = terrain.get_height_at_position(plane.global_position)

	var is_midair = plane_height > plane_terrain_height + 15.0

	# If plane is too high, spawn on terrain
	if exit_pos.y > terrain_height + 10:
		exit_pos.y = terrain_height + 2.0  # Spawn on terrain with offset
	else:
		exit_pos.y = max(exit_pos.y, terrain_height + 2.0)

	player.global_position = exit_pos
	player.rotation = Vector3.ZERO

	# If exiting mid-air, let plane fall
	if is_midair:
		plane.player_controlling = false
		plane.set_physics_process(true)  # Keep physics running so it falls
		print("Exited plane mid-flight! Plane is falling...")
	else:
		plane.player_controlling = true
		plane.set_physics_process(false)

	set_mode(GameMode.WALKING)
	print("Exited plane - WASD to walk, Mouse to look, E to enter plane or shop")

func enter_plane() -> void:
	if current_mode != GameMode.WALKING:
		return

	# Check if player is close enough to plane
	var distance = player.global_position.distance_to(plane.global_position)
	if distance > 20:
		print("Too far from plane! Get closer to enter.")
		return

	# Check if plane has crashed
	if plane.is_crashed:
		print("Plane is destroyed! Cannot enter.")
		return

	# Refuel if near runway (within 100m of origin)
	var runway_distance = Vector2(plane.global_position.x, plane.global_position.z).length()
	if runway_distance < 100:
		plane.refuel()

	# Reset player control
	plane.player_controlling = true

	set_mode(GameMode.FLYING)
	print("Entered plane - Ready to fly!")

func set_mode(mode: GameMode) -> void:
	current_mode = mode

	if mode == GameMode.FLYING:
		# Enable plane, disable player
		plane.set_physics_process(true)
		plane.visible = true
		if plane_camera:
			plane_camera.current = true
		player.set_active(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if shop_ui:
			shop_ui.visible = false
	elif mode == GameMode.WALKING:
		# Enable player, plane physics handled by exit_plane()
		# Don't stop plane physics here - it might be falling
		if plane.player_controlling:
			plane.set_physics_process(false)
			plane.velocity = Vector3.ZERO
		player.set_active(true)
		if shop_ui:
			shop_ui.visible = false
	elif mode == GameMode.CRASHED:
		# Disable everything
		plane.set_physics_process(false)
		player.set_active(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if shop_ui:
			shop_ui.visible = false
	elif mode == GameMode.SHOPPING:
		# Show shop UI
		plane.set_physics_process(false)
		player.set_active(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if shop_ui:
			shop_ui.visible = true
			populate_shop_ui()

func open_shop() -> void:
	set_mode(GameMode.SHOPPING)
	if shop_manager:
		shop_manager.open_shop()

func close_shop() -> void:
	set_mode(GameMode.WALKING)
	if shop_manager:
		shop_manager.close_shop()

func _on_shop_opened() -> void:
	pass

func _on_shop_closed() -> void:
	pass

func _on_currency_changed(new_amount: int) -> void:
	update_currency_display()

func _on_plane_selected(plane_id: String) -> void:
	apply_selected_plane()

func update_currency_display() -> void:
	if currency_label and shop_manager:
		currency_label.text = "FC: %d" % shop_manager.get_currency()

func update_score_display() -> void:
	if score_label:
		var high_score = 0
		if save_manager:
			high_score = save_manager.get_high_score()
		score_label.text = "Score: %d | Rings: %d | Best: %d" % [current_score, rings_collected, high_score]

func flash_ring_collected(ring_node: Node3D) -> void:
	# Visual feedback: briefly change ring color to green then back
	var ring_mesh = ring_node.get_node_or_null("RingMesh")
	if ring_mesh:
		# Create a green flash material
		var flash_material = StandardMaterial3D.new()
		flash_material.albedo_color = Color(0.2, 1.0, 0.3)  # Bright green
		flash_material.emission_enabled = true
		flash_material.emission = Color(0.2, 1.0, 0.3)
		flash_material.emission_energy_multiplier = 2.0

		# Store original material
		var original_material = ring_mesh.get_surface_override_material(0)

		# Apply flash
		ring_mesh.set_surface_override_material(0, flash_material)

		# Reset after delay using a tween
		var tween = create_tween()
		tween.tween_callback(func(): ring_mesh.set_surface_override_material(0, original_material)).set_delay(0.3)

func apply_selected_plane() -> void:
	if not plane_data or not save_manager:
		return

	var plane_id = save_manager.get_selected_plane()
	var data = plane_data.get_plane(plane_id)

	# Apply stats to plane controller
	if plane.has_method("apply_plane_stats"):
		plane.apply_plane_stats(data)

func populate_shop_ui() -> void:
	if not shop_ui or not plane_data or not shop_manager:
		return

	# Update currency display in shop
	var currency_shop_label = shop_ui.get_node_or_null("Panel/CurrencyShopLabel")
	if currency_shop_label:
		currency_shop_label.text = "Your Flight Coins: %d FC" % shop_manager.get_currency()

	# Get the grid container for planes
	var grid = shop_ui.get_node_or_null("Panel/ScrollContainer/PlaneGrid")
	if not grid:
		return

	# Clear existing items
	for child in grid.get_children():
		child.queue_free()

	# Wait for cleanup
	await get_tree().process_frame

	# Add all planes
	var plane_ids = plane_data.get_all_plane_ids()
	for plane_id in plane_ids:
		var data = plane_data.get_plane(plane_id)
		var is_owned = shop_manager.is_plane_owned(plane_id)
		var is_selected = shop_manager.get_selected_plane() == plane_id

		# Create plane card
		var card = create_plane_card(plane_id, data, is_owned, is_selected)
		grid.add_child(card)

func create_plane_card(plane_id: String, data: Dictionary, is_owned: bool, is_selected: bool) -> Control:
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(200, 150)

	var vbox = VBoxContainer.new()
	card.add_child(vbox)

	# Name label
	var name_label = Label.new()
	name_label.text = data["name"]
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_label)

	# Speed label
	var speed_label = Label.new()
	var speed_kmh = int(data["max_speed"] * 3.6)
	speed_label.text = "Speed: %d km/h" % speed_kmh
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(speed_label)

	# Price / Status label
	var status_label = Label.new()
	if is_selected:
		status_label.text = "SELECTED"
		status_label.add_theme_color_override("font_color", Color.GREEN)
	elif is_owned:
		status_label.text = "OWNED"
		status_label.add_theme_color_override("font_color", Color.YELLOW)
	else:
		status_label.text = "%d FC" % data["price"]
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(status_label)

	# Button
	var button = Button.new()
	if is_selected:
		button.text = "SELECTED"
		button.disabled = true
	elif is_owned:
		button.text = "SELECT"
		button.pressed.connect(func(): _on_select_plane(plane_id))
	else:
		button.text = "BUY"
		button.pressed.connect(func(): _on_buy_plane(plane_id))
	vbox.add_child(button)

	return card

func _on_buy_plane(plane_id: String) -> void:
	if shop_manager.buy_plane(plane_id):
		populate_shop_ui()  # Refresh UI
		update_currency_display()

func _on_select_plane(plane_id: String) -> void:
	if shop_manager.select_plane(plane_id):
		populate_shop_ui()  # Refresh UI
		apply_selected_plane()

# Called by ring when plane passes through
func award_ring_currency(ring_node: Node3D = null) -> void:
	if shop_manager:
		shop_manager.add_currency(CURRENCY_PER_RING)
		update_currency_display()

	# Update score
	rings_collected += 1
	var points = POINTS_PER_RING

	# Speed bonus: extra points if flying fast (over 150 km/h)
	var speed_kmh = plane.current_speed * 3.6
	if speed_kmh > 150:
		points += POINTS_SPEED_BONUS
		print("+%d points (SPEED BONUS!) | +%d FC" % [points, CURRENCY_PER_RING])
	else:
		print("+%d points | +%d FC" % [points, CURRENCY_PER_RING])

	current_score += points
	update_score_display()

	# Visual feedback on the ring
	if ring_node:
		flash_ring_collected(ring_node)

# Called by shop building area
func set_player_in_shop_area(inside: bool) -> void:
	player_in_shop_area = inside
	if inside:
		print("Press E to open shop")

func restart_game() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()

# Shop area detection signals
func _on_shop_area_body_entered(body: Node3D) -> void:
	if body == player:
		set_player_in_shop_area(true)

func _on_shop_area_body_exited(body: Node3D) -> void:
	if body == player:
		set_player_in_shop_area(false)

# Ring detection - award currency and score when plane flies through
func _on_ring_body_entered(body: Node3D) -> void:
	if body == plane and current_mode == GameMode.FLYING:
		# Find the closest ring to flash
		var closest_ring = find_closest_ring()
		award_ring_currency(closest_ring)

func find_closest_ring() -> Node3D:
	var landmarks = get_node_or_null("Landmarks")
	if not landmarks:
		return null

	var closest_ring: Node3D = null
	var closest_dist: float = 100.0  # Max search distance
	var active_plane = local_plane if local_plane else plane

	for child in landmarks.get_children():
		if child.name.begins_with("Ring"):
			var dist = active_plane.global_position.distance_to(child.global_position)
			if dist < closest_dist:
				closest_dist = dist
				closest_ring = child

	return closest_ring

# ========== MULTIPLAYER FUNCTIONS ==========

func open_multiplayer_menu() -> void:
	if not lobby_ui:
		# Load and instantiate lobby UI
		var lobby_scene = load("res://scenes/lobby.tscn")
		lobby_ui = lobby_scene.instantiate()
		$UI.add_child(lobby_ui)
		lobby_ui.game_started.connect(_on_multiplayer_game_started)
		lobby_ui.lobby_closed.connect(_on_lobby_closed)

	lobby_ui.show()
	lobby_ui.show_lobby()
	current_mode = GameMode.LOBBY

	# Pause game while in lobby
	plane.set_physics_process(false)
	player.set_active(false)

func close_multiplayer_menu() -> void:
	if lobby_ui:
		lobby_ui.hide()

	current_mode = GameMode.WALKING
	player.set_active(true)

func _on_lobby_closed() -> void:
	close_multiplayer_menu()

func _on_multiplayer_game_started() -> void:
	print("Multiplayer game starting!")
	is_multiplayer = true

	# Hide the original single-player plane
	if plane:
		plane.visible = false
		plane.set_physics_process(false)

	# Spawn planes for all connected players
	if network_manager:
		var players = network_manager.get_players()
		for peer_id in players.keys():
			spawn_multiplayer_plane(peer_id)

	# Set mode to flying with local plane
	if local_plane:
		current_mode = GameMode.FLYING
		var camera = local_plane.get_node_or_null("CameraPivot/Camera3D")
		if camera:
			camera.current = true
	else:
		current_mode = GameMode.WALKING

func spawn_multiplayer_plane(peer_id: int) -> void:
	if player_planes.has(peer_id):
		return  # Already spawned

	if not multiplayer_plane_scene:
		print("Error: Multiplayer plane scene not loaded!")
		return

	var new_plane = multiplayer_plane_scene.instantiate()
	new_plane.name = "Plane_" + str(peer_id)

	# Get spawn point based on player index
	var player_index = player_planes.size()
	var spawn_pos = spawn_points[player_index % spawn_points.size()]
	new_plane.global_position = spawn_pos
	new_plane.rotation = Vector3(0, PI, 0)  # Face down runway

	# Set multiplayer authority
	new_plane.set_multiplayer_authority(peer_id)

	# Add to scene
	add_child(new_plane)
	player_planes[peer_id] = new_plane

	# Set up the plane
	new_plane.set_multiplayer_owner(peer_id)

	# Connect crash signal
	new_plane.crashed.connect(_on_multiplayer_plane_crashed.bind(peer_id))

	# Check if this is the local player's plane
	var local_id = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	if peer_id == local_id:
		local_plane = new_plane
		# Update the plane reference for existing systems
		apply_selected_plane_to(new_plane)

	print("Spawned plane for peer ", peer_id, " at ", spawn_pos)

func _on_player_connected(peer_id: int) -> void:
	if is_multiplayer:
		# Spawn a plane for the new player (host does this)
		if network_manager and network_manager.is_server():
			spawn_multiplayer_plane(peer_id)
			# Tell all clients to spawn this plane
			rpc("_remote_spawn_plane", peer_id)

func _on_player_disconnected(peer_id: int) -> void:
	if player_planes.has(peer_id):
		var plane_to_remove = player_planes[peer_id]
		player_planes.erase(peer_id)
		plane_to_remove.queue_free()
		print("Removed plane for disconnected peer ", peer_id)

@rpc("authority", "reliable")
func _remote_spawn_plane(peer_id: int) -> void:
	spawn_multiplayer_plane(peer_id)

func _on_multiplayer_plane_crashed(peer_id: int) -> void:
	if not player_planes.has(peer_id):
		return

	var crashed_plane = player_planes[peer_id]

	# Spawn explosion
	spawn_explosion(crashed_plane.global_position)

	# Check if this is the local player
	var local_id = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	if peer_id == local_id:
		# Local player crashed
		print("YOU CRASHED! Respawning...")
		check_and_save_high_score()

		# Respawn after delay
		await get_tree().create_timer(3.0).timeout
		respawn_local_plane()

func respawn_local_plane() -> void:
	if not local_plane:
		return

	var local_id = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var player_index = 0

	# Find our index
	var idx = 0
	for pid in player_planes.keys():
		if pid == local_id:
			player_index = idx
			break
		idx += 1

	# Reset plane
	var spawn_pos = spawn_points[player_index % spawn_points.size()]
	local_plane.global_position = spawn_pos
	local_plane.rotation = Vector3(0, PI, 0)
	local_plane.is_crashed = false
	local_plane.visible = true
	local_plane.current_speed = 0.0
	local_plane.throttle = 0.0
	local_plane.engine_on = false
	local_plane.velocity = Vector3.ZERO

	# Reset score for this session
	current_score = 0
	rings_collected = 0
	update_score_display()

func apply_selected_plane_to(target_plane: CharacterBody3D) -> void:
	if not plane_data or not save_manager:
		return

	var plane_id = save_manager.get_selected_plane()
	var data = plane_data.get_plane(plane_id)

	if target_plane.has_method("apply_plane_stats"):
		target_plane.apply_plane_stats(data)

func get_local_plane() -> CharacterBody3D:
	return local_plane if local_plane else plane
