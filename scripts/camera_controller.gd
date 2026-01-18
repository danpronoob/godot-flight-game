extends Camera3D

## Camera that follows the plane with smooth movement
## Supports toggle between chase camera and cockpit view
## Uses damped spring system for natural feel
## Only activates for local player's plane in multiplayer

@export var follow_speed: float = 5.0
@export var look_ahead: float = 2.0
@export var height_offset: float = 3.0
@export var distance: float = 10.0

# Separate smoothing for different axes (more responsive yaw, smoother pitch/roll)
@export var yaw_smoothing: float = 8.0
@export var pitch_smoothing: float = 4.0
@export var roll_smoothing: float = 3.0

# Position lag settings
@export var position_smoothing: float = 6.0
@export var velocity_look_ahead: float = 0.3  # How much camera looks ahead based on velocity

# Bank tilt - camera tilts slightly when plane banks
@export var bank_tilt_amount: float = 0.15  # How much camera tilts with plane roll
@export var bank_tilt_smoothing: float = 3.0

# FOV smoothing
@export var fov_smoothing: float = 4.0

# Camera shake for effects
var shake_amount: float = 0.0
var shake_decay: float = 5.0

# Cockpit view toggle
var cockpit_mode: bool = false
var cockpit_camera: Camera3D = null

# Internal smoothing state
var _current_yaw: float = 0.0
var _current_pitch: float = 0.0
var _current_roll: float = 0.0
var _current_bank_tilt: float = 0.0
var _target_fov: float = 70.0
var _velocity_offset: Vector3 = Vector3.ZERO

@onready var plane: CharacterBody3D = get_node("../..")
@onready var pivot: Node3D = get_node("..")

func _ready() -> void:
	# Set initial position behind plane
	position = Vector3(0, height_offset, distance)
	# Look slightly down at the plane
	rotation_degrees = Vector3(-10, 0, 0)

	# Initialize smoothing state from plane's current rotation
	if plane:
		var rot = plane.global_rotation
		_current_yaw = rot.y
		_current_pitch = rot.x
		_current_roll = rot.z

	# Find cockpit camera if it exists
	var cockpit = plane.get_node_or_null("Cockpit")
	if cockpit:
		cockpit_camera = cockpit.get_node_or_null("CockpitCamera")

	# Disable camera for remote players (after a frame to let plane set up)
	await get_tree().process_frame
	_check_local_player()

func _check_local_player() -> void:
	if plane and "is_local_player" in plane:
		if not plane.is_local_player:
			current = false
			if cockpit_camera:
				cockpit_camera.current = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_view"):
		toggle_cockpit_view()

func toggle_cockpit_view() -> void:
	# Find cockpit camera if not already found
	if cockpit_camera == null:
		var cockpit = plane.get_node_or_null("Cockpit")
		if cockpit:
			cockpit_camera = cockpit.get_node_or_null("CockpitCamera")

	if cockpit_camera == null:
		print("No cockpit camera found!")
		return

	cockpit_mode = !cockpit_mode

	if cockpit_mode:
		# Switch to cockpit view
		current = false
		cockpit_camera.current = true
		print("Switched to cockpit view")
	else:
		# Switch back to chase camera
		cockpit_camera.current = false
		current = true
		print("Switched to chase camera")

func is_cockpit_mode() -> bool:
	return cockpit_mode

func _physics_process(delta: float) -> void:
	if not plane:
		return

	# Only process for local player's plane
	if plane.has_method("is_local_player") or "is_local_player" in plane:
		if not plane.is_local_player:
			return

	# Get target rotation from plane
	var target_rotation = plane.global_rotation

	# Smooth each axis separately for better feel
	# Yaw is more responsive (looking left/right)
	_current_yaw = lerp_angle(_current_yaw, target_rotation.y, yaw_smoothing * delta)
	# Pitch is moderately smooth (looking up/down)
	_current_pitch = lerp_angle(_current_pitch, target_rotation.x, pitch_smoothing * delta)
	# Roll is the smoothest (banking)
	_current_roll = lerp_angle(_current_roll, target_rotation.z, roll_smoothing * delta)

	# Apply smoothed rotation to pivot
	pivot.global_rotation = Vector3(_current_pitch, _current_yaw, _current_roll)

	# Velocity-based look-ahead: camera looks slightly ahead of where plane is going
	var plane_velocity = plane.velocity if plane.velocity else Vector3.ZERO
	var target_offset = plane_velocity * velocity_look_ahead
	_velocity_offset = _velocity_offset.lerp(target_offset, position_smoothing * delta)

	# Bank tilt effect - camera tilts opposite to plane roll for immersion
	var target_bank = -plane.global_rotation.z * bank_tilt_amount
	_current_bank_tilt = lerp(_current_bank_tilt, target_bank, bank_tilt_smoothing * delta)
	rotation.z = _current_bank_tilt

	# Smooth FOV transitions based on speed
	var speed_ratio = plane.get_speed() / plane.max_speed
	_target_fov = lerp(70.0, 85.0, speed_ratio)
	fov = lerp(fov, _target_fov, fov_smoothing * delta)

	# Camera shake decay
	if shake_amount > 0:
		shake_amount = max(0, shake_amount - shake_decay * delta)
		apply_shake()

func apply_shake() -> void:
	if shake_amount > 0:
		var shake_offset = Vector3(
			randf_range(-shake_amount, shake_amount),
			randf_range(-shake_amount, shake_amount),
			0
		)
		position += shake_offset

func add_shake(amount: float) -> void:
	shake_amount = max(shake_amount, amount)

func reset_smoothing() -> void:
	## Call this after game restart to prevent camera snapping
	if plane:
		var rot = plane.global_rotation
		_current_yaw = rot.y
		_current_pitch = rot.x
		_current_roll = rot.z
	_current_bank_tilt = 0.0
	_velocity_offset = Vector3.ZERO
	fov = 70.0
	_target_fov = 70.0
