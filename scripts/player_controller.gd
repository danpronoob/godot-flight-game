extends CharacterBody3D

## Player Controller for walking on foot
## Controls: WASD to move, Mouse to look, Space to jump, E to enter plane

@export var walk_speed: float = 5.0
@export var run_speed: float = 10.0
@export var jump_velocity: float = 6.0
@export var mouse_sensitivity: float = 0.003

var gravity: float = 15.0
var is_active: bool = false

# Terrain reference
var terrain: Node3D = null

# Water parameters
var water_level: float = 0.8
var lake_center: Vector3 = Vector3(-200, 0, 200)
var lake_radius: float = 200.0
var is_swimming: bool = false
var swim_speed: float = 3.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var head_mesh: MeshInstance3D = $PlayerBody/Head
@onready var left_arm: MeshInstance3D = $PlayerBody/LeftArm
@onready var right_arm: MeshInstance3D = $PlayerBody/RightArm
@onready var left_leg: MeshInstance3D = $PlayerBody/LeftLeg
@onready var right_leg: MeshInstance3D = $PlayerBody/RightLeg

# Animation
var walk_cycle: float = 0.0
var walk_swing_speed: float = 10.0
var walk_swing_amount: float = 0.5

func _ready() -> void:
	set_active(false)
	# Get terrain reference
	terrain = get_node_or_null("/root/Main/Ground")

func set_active(active: bool) -> void:
	is_active = active
	set_physics_process(active)
	set_process_input(active)
	if camera:
		camera.current = active
	# Keep head visible for third person view
	if head_mesh:
		head_mesh.visible = true
	if active:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _input(event: InputEvent) -> void:
	if not is_active:
		return

	if event is InputEventMouseMotion:
		# Rotate player left/right
		rotate_y(-event.relative.x * mouse_sensitivity)
		# Rotate camera up/down
		if camera_pivot:
			camera_pivot.rotate_x(-event.relative.y * mouse_sensitivity)
			camera_pivot.rotation.x = clamp(camera_pivot.rotation.x, -PI/2, PI/2)

func get_terrain_height() -> float:
	if terrain and terrain.has_method("get_height_at_position"):
		return terrain.get_height_at_position(global_position)
	return 0.0

func is_over_water() -> bool:
	# Check if position is within any part of the lake
	var dist_to_lake = Vector2(global_position.x - lake_center.x, global_position.z - lake_center.z).length()
	if dist_to_lake < lake_radius:
		return true
	# Lake arm 1
	var arm1_center = Vector3(-100, 0, 140)
	var dist_to_arm1 = Vector2(global_position.x - arm1_center.x, global_position.z - arm1_center.z).length()
	if dist_to_arm1 < 100:
		return true
	# Lake arm 2
	var arm2_center = Vector3(-280, 0, 290)
	var dist_to_arm2 = Vector2(global_position.x - arm2_center.x, global_position.z - arm2_center.z).length()
	if dist_to_arm2 < 80:
		return true
	return false

func _physics_process(delta: float) -> void:
	if not is_active:
		return

	# Check if in water
	is_swimming = is_over_water() and global_position.y <= water_level + 1.5

	if is_swimming:
		# Float on water
		global_position.y = water_level + 1.0
		velocity.y = 0

		# Swimming movement (slower)
		var input_dir := Vector2.ZERO
		if Input.is_action_pressed("move_forward"):
			input_dir.y -= 1
		if Input.is_action_pressed("move_backward"):
			input_dir.y += 1
		if Input.is_action_pressed("move_left"):
			input_dir.x -= 1
		if Input.is_action_pressed("move_right"):
			input_dir.x += 1

		input_dir = input_dir.normalized()
		var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

		if direction:
			velocity.x = direction.x * swim_speed
			velocity.z = direction.z * swim_speed
		else:
			velocity.x = move_toward(velocity.x, 0, swim_speed)
			velocity.z = move_toward(velocity.z, 0, swim_speed)

		move_and_slide()
		animate_walk(delta, direction != Vector3.ZERO)
		return

	# Apply gravity
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Handle jump
	if Input.is_action_just_pressed("player_jump") and is_on_floor():
		velocity.y = jump_velocity

	# Get input direction
	var input_dir := Vector2.ZERO
	if Input.is_action_pressed("move_forward"):
		input_dir.y -= 1
	if Input.is_action_pressed("move_backward"):
		input_dir.y += 1
	if Input.is_action_pressed("move_left"):
		input_dir.x -= 1
	if Input.is_action_pressed("move_right"):
		input_dir.x += 1

	input_dir = input_dir.normalized()

	# Calculate movement direction relative to player rotation
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	# Choose speed (run with shift)
	var speed = run_speed if Input.is_action_pressed("throttle_up") else walk_speed

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	move_and_slide()

	# Safety check: prevent falling through terrain
	var terrain_height = get_terrain_height()
	if global_position.y < terrain_height + 0.5:
		global_position.y = terrain_height + 1.0
		if velocity.y < 0:
			velocity.y = 0

	# Animate walking
	animate_walk(delta, direction != Vector3.ZERO)

func animate_walk(delta: float, is_moving: bool) -> void:
	var is_running = Input.is_action_pressed("throttle_up")

	if is_moving:
		# Faster and bigger swings when running
		var speed_mult = 1.8 if is_running else 1.0
		var swing_mult = 1.5 if is_running else 1.0

		# Advance walk cycle
		walk_cycle += delta * walk_swing_speed * speed_mult
		var swing = sin(walk_cycle) * walk_swing_amount * swing_mult

		# Swing legs opposite to each other
		if left_leg:
			left_leg.rotation.x = swing
		if right_leg:
			right_leg.rotation.x = -swing

		# Swing arms opposite to legs
		if left_arm:
			left_arm.rotation.x = -swing
		if right_arm:
			right_arm.rotation.x = swing
	else:
		# Return to neutral when not moving
		walk_cycle = 0.0
		if left_leg:
			left_leg.rotation.x = lerp(left_leg.rotation.x, 0.0, 10.0 * delta)
		if right_leg:
			right_leg.rotation.x = lerp(right_leg.rotation.x, 0.0, 10.0 * delta)
		if left_arm:
			left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, 10.0 * delta)
		if right_arm:
			right_arm.rotation.x = lerp(right_arm.rotation.x, 0.0, 10.0 * delta)

func get_player_position() -> Vector3:
	return global_position
