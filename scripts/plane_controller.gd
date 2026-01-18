extends CharacterBody3D

## Flight Controller for 3D Plane
## Controls: WASD for pitch/roll, Arrow keys for fine control, Shift/Space for throttle
## Supports multiplayer with authority checks

signal crashed

# Multiplayer state
var is_local_player: bool = true  # True if this plane is controlled by local player
var peer_id: int = 0  # Network peer ID that owns this plane

# Interpolation for remote players
var _target_position: Vector3
var _target_rotation: Vector3
var _interpolation_speed: float = 15.0

# Flight parameters
@export var max_speed: float = 100.0  # meters per second
@export var min_speed: float = 20.0   # stall speed
@export var acceleration: float = 15.0
@export var deceleration: float = 8.0

@export var pitch_speed: float = 0.6
@export var roll_speed: float = 0.8
@export var yaw_speed: float = 0.3

@export var lift_coefficient: float = 0.02
@export var drag_coefficient: float = 0.01
@export var gravity_strength: float = 35.0

# Auto-leveling
@export var auto_level_speed: float = 1.0  # How fast the plane returns to neutral

# Fuel system
@export var max_fuel: float = 100.0  # Liters
@export var fuel_consumption_rate: float = 0.5  # Liters per second at full throttle
var current_fuel: float = 100.0

# Water parameters
@export var water_level: float = 0.8  # Y position of water surface
@export var water_drag: float = 5.0  # Drag when on water
var is_on_water: bool = false

# Lake bounds (approximate center and radius)
var lake_center: Vector3 = Vector3(-200, 0, 200)
var lake_radius: float = 200.0

# Terrain reference for height queries
var terrain_generator: Node3D = null

# Current state
var current_speed: float = 50.0
var throttle: float = 0.5  # 0.0 to 1.0
var pitch_input: float = 0.0
var roll_input: float = 0.0
var yaw_input: float = 0.0
var is_crashed: bool = false
var engine_on: bool = true
var player_controlling: bool = true  # False when player exits mid-flight

# References
@onready var speed_label: Label = get_node("../UI/HUD/SpeedLabel")
@onready var altitude_label: Label = get_node("../UI/HUD/AltitudeLabel")
@onready var throttle_label: Label = get_node("../UI/HUD/ThrottleLabel")
@onready var propeller: Node3D = $PlaneMesh/Propeller
@onready var engine_sound: AudioStreamPlayer3D = $EngineSound

# Cockpit display references
var cockpit_speed_label: Label3D = null
var cockpit_alt_label: Label3D = null
var cockpit_throttle_label: Label3D = null

# Sound generation
var audio_generator: AudioStreamGenerator
var playback: AudioStreamGeneratorPlayback
var sound_phase: float = 0.0

func _ready() -> void:
	# Start parked on runway (no velocity)
	current_speed = 0.0
	throttle = 0.0
	is_crashed = false
	engine_on = false

	# Get terrain generator reference
	terrain_generator = get_node_or_null("/root/Main/Ground")

	# Set up engine sound generator
	setup_engine_sound()

	# Get cockpit display references
	var cockpit = get_node_or_null("Cockpit")
	if cockpit:
		var dashboard = cockpit.get_node_or_null("Dashboard")
		if dashboard:
			cockpit_speed_label = dashboard.get_node_or_null("SpeedLabel")
			cockpit_alt_label = dashboard.get_node_or_null("AltLabel")
			cockpit_throttle_label = dashboard.get_node_or_null("ThrottleLabel")

	# Initialize interpolation targets
	_target_position = global_position
	_target_rotation = rotation

	# Set up multiplayer authority if in multiplayer mode
	_setup_multiplayer()

func _setup_multiplayer() -> void:
	# Check if we're in a multiplayer game
	if not multiplayer or not multiplayer.has_multiplayer_peer():
		is_local_player = true
		return

	# Get authority from node or name
	var authority = get_multiplayer_authority()
	var local_id = multiplayer.get_unique_id()

	is_local_player = authority == local_id
	peer_id = authority

	# If we're not the authority, disable our camera
	if not is_local_player:
		var camera = get_node_or_null("CameraPivot/Camera3D")
		if camera:
			camera.current = false

func set_multiplayer_owner(new_peer_id: int) -> void:
	peer_id = new_peer_id
	set_multiplayer_authority(new_peer_id)

	var local_id = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	is_local_player = peer_id == local_id

	# Enable/disable camera based on ownership
	var camera = get_node_or_null("CameraPivot/Camera3D")
	if camera:
		camera.current = is_local_player

func setup_engine_sound() -> void:
	audio_generator = AudioStreamGenerator.new()
	audio_generator.mix_rate = 22050
	audio_generator.buffer_length = 0.1
	if engine_sound:
		engine_sound.stream = audio_generator
		engine_sound.play()
		playback = engine_sound.get_stream_playback()

func _physics_process(delta: float) -> void:
	if is_crashed:
		stop_engine_effects()
		return

	# For remote players, interpolate position/rotation
	if not is_local_player:
		_interpolate_remote_state(delta)
		update_propeller(delta)
		update_engine_sound()
		return

	# If player is not controlling (exited mid-flight), just apply gravity
	if not player_controlling:
		apply_abandoned_physics(delta)
		move_and_slide()
		check_crash()
		return

	handle_input(delta)
	consume_fuel(delta)
	apply_flight_physics(delta)
	update_hud()
	move_and_slide()

	# Update propeller and sound
	update_propeller(delta)
	update_engine_sound()

	# Check for collisions after moving
	check_crash()

func _interpolate_remote_state(delta: float) -> void:
	# Smoothly interpolate position and rotation for remote players
	# The MultiplayerSynchronizer will update the actual values
	# This provides visual smoothing
	pass  # Position/rotation are synced via MultiplayerSynchronizer

func apply_abandoned_physics(delta: float) -> void:
	# Plane falls with gravity when player exits mid-flight
	# Engine off, no lift, just gravity
	engine_on = false
	throttle = 0.0

	# Decelerate forward speed due to drag
	current_speed = max(current_speed - deceleration * 2.0 * delta, 0.0)

	# Apply gravity (falling)
	velocity.y -= gravity_strength * delta

	# Forward velocity based on orientation (gliding down)
	var forward = -global_transform.basis.z
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed

	# Nose down gradually (plane pitches forward as it falls)
	rotation.x = lerp(rotation.x, 0.5, delta * 0.5)  # Pitch down

	# Update propeller (slowing down)
	update_propeller(delta)

func handle_input(delta: float) -> void:
	# Engine toggle (Q key)
	if Input.is_action_just_pressed("toggle_engine"):
		if engine_on:
			engine_on = false
		elif current_fuel > 0:
			engine_on = true
		else:
			print("No fuel! Return to runway to refuel.")

	# Throttle control (Shift = up, Ctrl/Space = down) - only if engine on
	if engine_on:
		if Input.is_action_pressed("throttle_up"):
			throttle = min(throttle + 0.5 * delta, 1.0)
		if Input.is_action_pressed("throttle_down"):
			throttle = max(throttle - 0.5 * delta, 0.0)

	# Pitch control (W/S or Up/Down arrows)
	pitch_input = 0.0
	if Input.is_action_pressed("move_forward") or Input.is_action_pressed("pitch_down"):
		pitch_input = 1.0  # Nose down
	if Input.is_action_pressed("move_backward") or Input.is_action_pressed("pitch_up"):
		pitch_input = -1.0  # Nose up

	# Roll control (A/D or Left/Right arrows)
	roll_input = 0.0
	if Input.is_action_pressed("move_left") or Input.is_action_pressed("roll_left"):
		roll_input = -1.0  # Roll left
	if Input.is_action_pressed("move_right") or Input.is_action_pressed("roll_right"):
		roll_input = 1.0  # Roll right

func consume_fuel(delta: float) -> void:
	if not engine_on or current_fuel <= 0:
		return

	# Consume fuel based on throttle (more throttle = more fuel)
	# Minimum consumption when engine idling (10% of rate)
	var consumption = fuel_consumption_rate * (0.1 + throttle * 0.9) * delta
	current_fuel = max(current_fuel - consumption, 0.0)

	# Engine stops when out of fuel
	if current_fuel <= 0:
		engine_on = false
		print("Out of fuel! Engine stopped.")

func apply_flight_physics(delta: float) -> void:
	# Calculate target speed based on throttle and engine state
	var target_speed: float
	if engine_on:
		target_speed = lerp(min_speed, max_speed, throttle)
	else:
		# Engine off - no thrust, speed decreases
		target_speed = 0.0

	# Accelerate/decelerate toward target speed
	if engine_on and current_speed < target_speed:
		current_speed = min(current_speed + acceleration * delta, target_speed)
	else:
		# Decelerate (faster when engine off)
		var decel = deceleration * (2.0 if not engine_on else 1.0)
		current_speed = max(current_speed - decel * delta, target_speed)

	# Apply rotation based on input
	rotate_object_local(Vector3.RIGHT, pitch_input * pitch_speed * delta)
	rotate_object_local(Vector3.FORWARD, roll_input * roll_speed * delta)

	# Auto-level when no input (return to neutral) - only if engine on and enough speed
	var is_stalling = current_speed < min_speed or (not engine_on and current_fuel <= 0)

	if is_stalling:
		# Stalling - nose pitches down, plane becomes harder to control
		rotation.x = lerp(rotation.x, 0.6, delta * 0.8)  # Pitch nose down
		# Random wobble when stalling
		rotation.z = lerp(rotation.z, sin(Time.get_ticks_msec() * 0.005) * 0.3, delta * 0.5)
	else:
		if pitch_input == 0.0:
			# Gradually level pitch (rotate toward 0)
			var current_pitch = rotation.x
			rotation.x = lerp(current_pitch, 0.0, auto_level_speed * delta)

		if roll_input == 0.0:
			# Gradually level roll (rotate toward 0)
			var current_roll_angle = rotation.z
			rotation.z = lerp(current_roll_angle, 0.0, auto_level_speed * delta)

	# Auto-yaw based on roll (coordinated turn)
	var current_roll = rotation.z
	rotate_object_local(Vector3.UP, current_roll * yaw_speed * delta)

	# Calculate lift based on speed and angle
	var speed_factor = current_speed / max_speed
	var lift = lift_coefficient * current_speed * current_speed

	# Get forward direction
	var forward = -global_transform.basis.z

	# Check if on ground (no lift when grounded)
	var ground_height = get_terrain_height()
	var altitude_agl = global_position.y - ground_height

	# Grounded if very close to terrain - don't include speed check
	# Speed only matters for determining if we CAN take off, not if we're on ground
	var is_on_ground = altitude_agl < 5.0

	# Can only fly if moving fast enough AND explicitly pitched up
	var has_takeoff_speed = current_speed >= min_speed
	var is_pitched_up = rotation.x < -0.05  # Nose pointing up
	var can_fly = has_takeoff_speed and is_pitched_up and altitude_agl > 3.0

	# Apply velocity - full 3D movement always
	velocity = forward * current_speed

	# Apply gravity (reduced by lift when moving fast enough)
	var effective_gravity = gravity_strength
	if true:
		# In the air - lift reduces gravity
		effective_gravity = gravity_strength * (1.0 - min(lift / gravity_strength, 0.95))
		if current_speed < min_speed:
			# Stalling - more gravity
			effective_gravity = gravity_strength * 1.5

		# Engine off in air = falling fast
		if not engine_on and not is_on_water:
			effective_gravity = gravity_strength * 2.5
			# Out of fuel = even worse, full stall
			if current_fuel <= 0:
				effective_gravity = gravity_strength * 4.0

	velocity.y -= effective_gravity * delta * 25

func get_terrain_height() -> float:
	# Get height of terrain at current position
	if terrain_generator and terrain_generator.has_method("get_height_at_position"):
		return terrain_generator.get_height_at_position(global_position)
	return 0.0  # Default to flat ground if no terrain

func is_over_water() -> bool:
	# Check if position is within any part of the lake
	# Main lake area
	var dist_to_lake = Vector2(global_position.x - lake_center.x, global_position.z - lake_center.z).length()
	if dist_to_lake < lake_radius:
		return true
	# Lake arm 1 (northeast)
	var arm1_center = Vector3(-100, 0, 140)
	var dist_to_arm1 = Vector2(global_position.x - arm1_center.x, global_position.z - arm1_center.z).length()
	if dist_to_arm1 < 100:
		return true
	# Lake arm 2 (southwest)
	var arm2_center = Vector3(-280, 0, 290)
	var dist_to_arm2 = Vector2(global_position.x - arm2_center.x, global_position.z - arm2_center.z).length()
	if dist_to_arm2 < 80:
		return true
	return false

func check_crash() -> void:
	# FIRST check if over water - this takes priority
	var over_water = is_over_water()

	if over_water and global_position.y < water_level + 5:
		# Float on water instead of crashing
		is_on_water = true
		if global_position.y < water_level + 2:
			global_position.y = water_level + 2
		# Level out on water
		rotation.x = lerp(rotation.x, 0.0, 0.1)
		rotation.z = lerp(rotation.z, 0.0, 0.1)
		# Apply water drag
		current_speed = max(current_speed - water_drag * get_physics_process_delta_time(), 0)
		return

	if not over_water:
		is_on_water = false

	# Get terrain height at current position
	var ground_height = get_terrain_height()
	var altitude_above_ground = global_position.y - ground_height

	# Check ground collision (only crash if not on water and falling fast)
	# Allow taxiing and parking on runway
	if altitude_above_ground < 2 and not is_on_water and velocity.y < -20:
		trigger_crash()
		return

	# Keep plane above ground when taxiing
	if altitude_above_ground < 3 and not is_on_water:
		global_position.y = ground_height + 3
		if velocity.y < 0:
			velocity.y = 0

	# Check collision with obstacles using the collision from move_and_slide
	for i in get_slide_collision_count():
		var collision = get_slide_collision(i)
		if collision:
			var collider = collision.get_collider()
			# Don't crash into ground when barely touching
			if collider and collider.name != "Ground":
				trigger_crash()
				return

func trigger_crash() -> void:
	if is_crashed:
		return
	is_crashed = true
	velocity = Vector3.ZERO
	current_speed = 0
	emit_signal("crashed")

func update_hud() -> void:
	# Calculate altitude above terrain
	var ground_height = get_terrain_height()
	var altitude_agl = global_position.y - ground_height  # AGL = Above Ground Level

	# Update 2D HUD
	if speed_label:
		speed_label.text = "Speed: %d km/h" % int(current_speed * 3.6)
	if altitude_label:
		altitude_label.text = "AGL: %d m | ASL: %d m" % [int(altitude_agl), int(global_position.y)]
	if throttle_label:
		var engine_status = "ON" if engine_on else "OFF"
		var fuel_percent = int((current_fuel / max_fuel) * 100)
		throttle_label.text = "Throttle: %d%% | Engine: %s | Fuel: %d%%" % [int(throttle * 100), engine_status, fuel_percent]

	# Update cockpit 3D displays
	if cockpit_speed_label:
		cockpit_speed_label.text = "SPD: %d" % int(current_speed * 3.6)
	if cockpit_alt_label:
		cockpit_alt_label.text = "AGL: %d" % int(altitude_agl)
	if cockpit_throttle_label:
		cockpit_throttle_label.text = "THR: %d%%" % int(throttle * 100)

func update_propeller(delta: float) -> void:
	if not propeller:
		return

	if engine_on:
		# Spin speed based on throttle (faster = more throttle)
		var spin_speed = 20.0 + throttle * 40.0  # 20-60 radians per second
		propeller.rotate_z(spin_speed * delta)
	# When engine off, propeller slowly stops (wind resistance)
	# We don't add rotation, so it just stays where it stopped

func update_engine_sound() -> void:
	if not playback:
		return

	# Fill audio buffer with engine sound
	var frames_available = playback.get_frames_available()
	if frames_available > 0:
		var base_freq = 80.0  # Base engine frequency
		var freq = base_freq + throttle * 120.0  # 80-200 Hz based on throttle
		var volume = 0.3 if engine_on else 0.0

		for i in range(frames_available):
			sound_phase += freq / 22050.0
			if sound_phase > 1.0:
				sound_phase -= 1.0

			# Generate rough engine sound (mix of frequencies)
			var sample = 0.0
			if engine_on:
				# Main tone
				sample += sin(sound_phase * TAU) * 0.4
				# Harmonics for rougher sound
				sample += sin(sound_phase * TAU * 2.0) * 0.2
				sample += sin(sound_phase * TAU * 3.0) * 0.1
				# Add some noise for realism
				sample += (randf() - 0.5) * 0.15
				sample *= volume

			playback.push_frame(Vector2(sample, sample))

func stop_engine_effects() -> void:
	# Clear sound buffer with silence when crashed
	if playback:
		var frames = playback.get_frames_available()
		for i in range(frames):
			playback.push_frame(Vector2.ZERO)

func get_speed() -> float:
	return current_speed

func get_altitude() -> float:
	return global_position.y

func reset() -> void:
	is_crashed = false
	current_speed = 50.0
	throttle = 0.5
	engine_on = true
	is_on_water = false

# Apply plane stats from PlaneData
func apply_plane_stats(data: Dictionary) -> void:
	if data.is_empty():
		return

	# Apply flight parameters
	max_speed = data.get("max_speed", max_speed)
	min_speed = data.get("min_speed", min_speed)
	acceleration = data.get("acceleration", acceleration)
	pitch_speed = data.get("pitch_speed", pitch_speed)
	roll_speed = data.get("roll_speed", roll_speed)
	yaw_speed = data.get("yaw_speed", yaw_speed)

	# Apply visual changes
	var plane_color: Color = data.get("color", Color.RED)
	var has_pontoons: bool = data.get("has_pontoons", false)

	# Update plane body color
	var body_mesh = $PlaneMesh
	if body_mesh:
		var material = StandardMaterial3D.new()
		material.albedo_color = plane_color
		material.metallic = 0.3
		material.roughness = 0.5
		body_mesh.set_surface_override_material(0, material)

	# Update wings color (slightly darker)
	var wings = $PlaneMesh/Wings
	if wings:
		var wing_material = StandardMaterial3D.new()
		wing_material.albedo_color = plane_color.darkened(0.1)
		wing_material.metallic = 0.3
		wing_material.roughness = 0.5
		wings.set_surface_override_material(0, wing_material)

	# Toggle pontoons visibility
	var left_pontoon = $PlaneMesh/LeftPontoon
	var right_pontoon = $PlaneMesh/RightPontoon
	var strut_fl = $PlaneMesh/StrutFL
	var strut_fr = $PlaneMesh/StrutFR
	var strut_bl = $PlaneMesh/StrutBL
	var strut_br = $PlaneMesh/StrutBR

	if left_pontoon:
		left_pontoon.visible = has_pontoons
	if right_pontoon:
		right_pontoon.visible = has_pontoons
	if strut_fl:
		strut_fl.visible = has_pontoons
	if strut_fr:
		strut_fr.visible = has_pontoons
	if strut_bl:
		strut_bl.visible = has_pontoons
	if strut_br:
		strut_br.visible = has_pontoons

	print("Applied plane stats: ", data.get("name", "Unknown"), " - Max Speed: ", max_speed, " m/s")

func refuel() -> void:
	current_fuel = max_fuel
	print("Plane refueled to %d L" % int(max_fuel))

func get_fuel_percent() -> int:
	return int((current_fuel / max_fuel) * 100)
