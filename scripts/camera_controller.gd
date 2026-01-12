extends Camera3D

## Camera that follows the plane with smooth movement

@export var follow_speed: float = 5.0
@export var look_ahead: float = 2.0
@export var height_offset: float = 3.0
@export var distance: float = 10.0

# Camera shake for effects
var shake_amount: float = 0.0
var shake_decay: float = 5.0

@onready var plane: CharacterBody3D = get_node("../..")
@onready var pivot: Node3D = get_node("..")

func _ready() -> void:
	# Set initial position behind plane
	position = Vector3(0, height_offset, distance)
	# Look slightly down at the plane
	rotation_degrees = Vector3(-10, 0, 0)

func _physics_process(delta: float) -> void:
	if not plane:
		return

	# Smooth follow - camera pivot follows plane rotation
	var target_rotation = plane.global_rotation
	pivot.global_rotation = pivot.global_rotation.lerp(target_rotation, follow_speed * delta)

	# Add speed-based FOV effect
	var speed_ratio = plane.get_speed() / plane.max_speed
	fov = lerp(70.0, 85.0, speed_ratio)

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
