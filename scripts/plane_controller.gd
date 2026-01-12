extends CharacterBody3D

## Flight Controller for 3D Plane
## Controls: WASD for pitch/roll, Arrow keys for fine control, Shift/Space for throttle

# Flight parameters
@export var max_speed: float = 100.0  # meters per second
@export var min_speed: float = 20.0   # stall speed
@export var acceleration: float = 15.0
@export var deceleration: float = 8.0

@export var pitch_speed: float = 1.5
@export var roll_speed: float = 2.0
@export var yaw_speed: float = 0.8

@export var lift_coefficient: float = 0.02
@export var drag_coefficient: float = 0.01
@export var gravity_strength: float = 9.8

# Current state
var current_speed: float = 50.0
var throttle: float = 0.5  # 0.0 to 1.0
var pitch_input: float = 0.0
var roll_input: float = 0.0
var yaw_input: float = 0.0

# References
@onready var speed_label: Label = get_node("../UI/HUD/SpeedLabel")
@onready var altitude_label: Label = get_node("../UI/HUD/AltitudeLabel")
@onready var throttle_label: Label = get_node("../UI/HUD/ThrottleLabel")

func _ready() -> void:
	# Start with some forward velocity
	current_speed = 50.0
	throttle = 0.5

func _physics_process(delta: float) -> void:
	handle_input(delta)
	apply_flight_physics(delta)
	update_hud()
	move_and_slide()

func handle_input(delta: float) -> void:
	# Throttle control (Shift = up, Ctrl/Space = down)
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
		roll_input = 1.0  # Roll left
	if Input.is_action_pressed("move_right") or Input.is_action_pressed("roll_right"):
		roll_input = -1.0  # Roll right

func apply_flight_physics(delta: float) -> void:
	# Calculate target speed based on throttle
	var target_speed = lerp(min_speed, max_speed, throttle)

	# Accelerate/decelerate toward target speed
	if current_speed < target_speed:
		current_speed = min(current_speed + acceleration * delta, target_speed)
	else:
		current_speed = max(current_speed - deceleration * delta, target_speed)

	# Apply rotation based on input
	rotate_object_local(Vector3.RIGHT, pitch_input * pitch_speed * delta)
	rotate_object_local(Vector3.FORWARD, roll_input * roll_speed * delta)

	# Auto-yaw based on roll (coordinated turn)
	var current_roll = rotation.z
	rotate_object_local(Vector3.UP, current_roll * yaw_speed * delta)

	# Calculate lift based on speed and angle
	var speed_factor = current_speed / max_speed
	var lift = lift_coefficient * current_speed * current_speed

	# Get forward direction
	var forward = -global_transform.basis.z

	# Apply velocity
	velocity = forward * current_speed

	# Apply gravity (reduced by lift when moving fast enough)
	var effective_gravity = gravity_strength * (1.0 - min(lift / gravity_strength, 0.95))
	if current_speed < min_speed:
		# Stalling - more gravity
		effective_gravity = gravity_strength * 1.5

	velocity.y -= effective_gravity * delta * 10

	# Ground collision prevention
	if global_position.y < 5:
		global_position.y = 5
		if velocity.y < 0:
			velocity.y = 0

func update_hud() -> void:
	if speed_label:
		speed_label.text = "Speed: %d km/h" % int(current_speed * 3.6)
	if altitude_label:
		altitude_label.text = "Altitude: %d m" % int(global_position.y)
	if throttle_label:
		throttle_label.text = "Throttle: %d%%" % int(throttle * 100)

func get_speed() -> float:
	return current_speed

func get_altitude() -> float:
	return global_position.y
