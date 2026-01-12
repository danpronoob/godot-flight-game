extends Node3D

## Main Game Manager
## Handles game state and overall game logic

@onready var plane: CharacterBody3D = $Plane

func _ready() -> void:
	print("Flight Game 3D - Ready for takeoff!")
	print("Controls:")
	print("  W/S: Pitch (nose down/up)")
	print("  A/D: Roll (bank left/right)")
	print("  Arrow keys: Fine control")
	print("  Shift: Increase throttle")
	print("  Space: Decrease throttle")
	print("  ESC: Restart")

func _process(_delta: float) -> void:
	# Check for restart
	if Input.is_action_just_pressed("ui_cancel"):
		restart_game()

func restart_game() -> void:
	get_tree().reload_current_scene()
