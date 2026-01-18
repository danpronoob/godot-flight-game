extends Node

## Shop Manager - Handles shop UI, purchases, and plane selection

signal currency_changed(new_amount: int)
signal plane_purchased(plane_id: String)
signal plane_selected(plane_id: String)
signal shop_opened
signal shop_closed

var plane_data: Node
var save_manager: Node
var is_shop_open: bool = false

func _ready() -> void:
	# These will be set by game_manager
	pass

func initialize(p_plane_data: Node, p_save_manager: Node) -> void:
	plane_data = p_plane_data
	save_manager = p_save_manager
	print("Shop Manager initialized")

func open_shop() -> void:
	is_shop_open = true
	emit_signal("shop_opened")
	print("Shop opened")

func close_shop() -> void:
	is_shop_open = false
	emit_signal("shop_closed")
	print("Shop closed")

func toggle_shop() -> void:
	if is_shop_open:
		close_shop()
	else:
		open_shop()

func buy_plane(plane_id: String) -> bool:
	if not plane_data or not save_manager:
		print("Shop not initialized!")
		return false

	# Check if already owned
	if save_manager.is_plane_unlocked(plane_id):
		print("Plane already owned: ", plane_id)
		return false

	# Get price
	var price = plane_data.get_price(plane_id)

	# Check if enough currency
	if save_manager.get_currency() < price:
		print("Not enough currency! Need: ", price, " Have: ", save_manager.get_currency())
		return false

	# Make purchase
	save_manager.spend_currency(price)
	save_manager.unlock_plane(plane_id)

	emit_signal("currency_changed", save_manager.get_currency())
	emit_signal("plane_purchased", plane_id)

	print("Purchased plane: ", plane_id, " for ", price, " FC")
	return true

func select_plane(plane_id: String) -> bool:
	if not save_manager:
		return false

	if not save_manager.is_plane_unlocked(plane_id):
		print("Plane not unlocked: ", plane_id)
		return false

	save_manager.set_selected_plane(plane_id)
	emit_signal("plane_selected", plane_id)

	print("Selected plane: ", plane_id)
	return true

func add_currency(amount: int) -> void:
	if save_manager:
		save_manager.add_currency(amount)
		emit_signal("currency_changed", save_manager.get_currency())

func get_currency() -> int:
	if save_manager:
		return save_manager.get_currency()
	return 0

func get_selected_plane() -> String:
	if save_manager:
		return save_manager.get_selected_plane()
	return "seaplane"

func is_plane_owned(plane_id: String) -> bool:
	if save_manager:
		return save_manager.is_plane_unlocked(plane_id)
	return false
