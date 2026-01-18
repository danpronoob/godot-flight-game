extends Node

## Save Manager - Handles saving and loading game progress

const SAVE_PATH = "user://flight_save.cfg"

var currency: int = 0
var unlocked_planes: Array = ["seaplane"]  # Seaplane is free/unlocked by default
var selected_plane: String = "seaplane"
var high_score: int = 0
var total_rings_collected: int = 0

signal data_loaded

func _ready() -> void:
	load_game()

func save_game() -> void:
	var config = ConfigFile.new()

	config.set_value("progress", "currency", currency)
	config.set_value("progress", "unlocked_planes", unlocked_planes)
	config.set_value("progress", "selected_plane", selected_plane)
	config.set_value("progress", "high_score", high_score)
	config.set_value("progress", "total_rings", total_rings_collected)

	var error = config.save(SAVE_PATH)
	if error != OK:
		print("Error saving game: ", error)
	else:
		print("Game saved! Currency: %d FC | High Score: %d" % [currency, high_score])

func load_game() -> void:
	var config = ConfigFile.new()
	var error = config.load(SAVE_PATH)

	if error != OK:
		# No save file exists yet, use defaults
		print("No save file found, starting fresh")
		currency = 0
		unlocked_planes = ["seaplane"]
		selected_plane = "seaplane"
		high_score = 0
		total_rings_collected = 0
	else:
		currency = config.get_value("progress", "currency", 0)
		unlocked_planes = config.get_value("progress", "unlocked_planes", ["seaplane"])
		selected_plane = config.get_value("progress", "selected_plane", "seaplane")
		high_score = config.get_value("progress", "high_score", 0)
		total_rings_collected = config.get_value("progress", "total_rings", 0)
		print("Game loaded! Currency: %d FC | High Score: %d | Total Rings: %d" % [currency, high_score, total_rings_collected])

	emit_signal("data_loaded")

func add_currency(amount: int) -> void:
	currency += amount
	save_game()

func spend_currency(amount: int) -> bool:
	if currency >= amount:
		currency -= amount
		save_game()
		return true
	return false

func unlock_plane(plane_id: String) -> void:
	if not unlocked_planes.has(plane_id):
		unlocked_planes.append(plane_id)
		save_game()

func is_plane_unlocked(plane_id: String) -> bool:
	return unlocked_planes.has(plane_id)

func set_selected_plane(plane_id: String) -> void:
	if is_plane_unlocked(plane_id):
		selected_plane = plane_id
		save_game()

func get_selected_plane() -> String:
	return selected_plane

func get_currency() -> int:
	return currency

# Score and ring tracking
func update_high_score(score: int) -> bool:
	if score > high_score:
		high_score = score
		save_game()
		return true  # New high score!
	return false

func add_rings_collected(count: int) -> void:
	total_rings_collected += count
	save_game()

func get_high_score() -> int:
	return high_score

func get_total_rings() -> int:
	return total_rings_collected

# Debug function to add currency for testing
func debug_add_currency(amount: int) -> void:
	currency += amount
	print("DEBUG: Added ", amount, " FC. Total: ", currency)
	save_game()
