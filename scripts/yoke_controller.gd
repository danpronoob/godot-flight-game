extends Node3D

# Yoke animation controller - syncs yoke movement with plane controls

@export var pitch_rotation: float = 20.0  # degrees of pitch tilt
@export var roll_rotation: float = 45.0   # degrees of roll rotation
@export var smoothing: float = 10.0       # animation smoothing speed

var plane: Node3D
var yoke_pivot: Node3D  # for pitch animation (tilts forward/back)
var yoke_body: Node3D   # for roll animation (rotates left/right)

func _ready() -> void:
	# Get reference to the plane (Cockpit is child of Plane)
	plane = get_parent().get_parent()

	# Get yoke components
	yoke_pivot = $YokePivot
	yoke_body = $YokePivot/YokeBody

func _process(delta: float) -> void:
	if plane == null or yoke_pivot == null or yoke_body == null:
		return

	# Get input values from plane controller
	var pitch_input = plane.pitch_input if plane.has_method("get") else 0.0
	var roll_input = plane.roll_input if plane.has_method("get") else 0.0

	# Try direct property access
	if "pitch_input" in plane:
		pitch_input = plane.pitch_input
	if "roll_input" in plane:
		roll_input = plane.roll_input

	# Pitch animation: tilt yoke column forward/back
	# pitch_input = 1.0 (W key, nose down) -> yoke tilts forward (positive X rotation)
	# pitch_input = -1.0 (S key, nose up) -> yoke tilts backward (negative X rotation)
	var target_pitch = pitch_input * pitch_rotation
	yoke_pivot.rotation_degrees.x = lerp(yoke_pivot.rotation_degrees.x, target_pitch, smoothing * delta)

	# Roll animation: rotate yoke body left/right
	# roll_input = 1.0 (D key, roll right) -> yoke rotates clockwise (negative Z rotation)
	# roll_input = -1.0 (A key, roll left) -> yoke rotates counter-clockwise (positive Z rotation)
	var target_roll = -roll_input * roll_rotation
	yoke_body.rotation_degrees.z = lerp(yoke_body.rotation_degrees.z, target_roll, smoothing * delta)
