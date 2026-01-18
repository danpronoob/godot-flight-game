extends Node

## Network Manager - Handles multiplayer connectivity
## Uses Godot 4's built-in ENet networking

signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_succeeded()
signal connection_failed()
signal server_disconnected()
signal players_updated()

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 8

# Connected players: peer_id -> player_data dictionary
var players: Dictionary = {}

# Local player info
var local_player_name: String = "Player"
var local_peer_id: int = 0

# Connection state
var is_host: bool = false
var is_connected: bool = false

func _ready() -> void:
	# Connect multiplayer signals
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_game(port: int = DEFAULT_PORT) -> Error:
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(port, MAX_PLAYERS)

	if error != OK:
		print("Failed to create server: ", error)
		return error

	multiplayer.multiplayer_peer = peer
	is_host = true
	is_connected = true
	local_peer_id = 1  # Host is always peer ID 1

	# Add host to players list
	_register_player(local_peer_id, local_player_name)

	print("Server started on port ", port)
	emit_signal("connection_succeeded")
	return OK

func join_game(ip: String, port: int = DEFAULT_PORT) -> Error:
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(ip, port)

	if error != OK:
		print("Failed to connect to server: ", error)
		return error

	multiplayer.multiplayer_peer = peer
	is_host = false

	print("Connecting to ", ip, ":", port)
	return OK

func disconnect_from_game() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

	players.clear()
	is_host = false
	is_connected = false
	local_peer_id = 0
	emit_signal("players_updated")

func _on_peer_connected(peer_id: int) -> void:
	print("Peer connected: ", peer_id)

	# If we're the host, send all player data to the new peer
	if is_host:
		# Send existing players to new peer
		for existing_id in players.keys():
			rpc_id(peer_id, "_receive_player_data", existing_id, players[existing_id])

	emit_signal("player_connected", peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	print("Peer disconnected: ", peer_id)

	if players.has(peer_id):
		players.erase(peer_id)
		emit_signal("players_updated")

	emit_signal("player_disconnected", peer_id)

func _on_connected_to_server() -> void:
	print("Connected to server!")
	is_connected = true
	local_peer_id = multiplayer.get_unique_id()

	# Register ourselves with the server
	rpc_id(1, "_register_player_on_server", local_peer_id, local_player_name)

	emit_signal("connection_succeeded")

func _on_connection_failed() -> void:
	print("Connection failed!")
	is_connected = false
	emit_signal("connection_failed")

func _on_server_disconnected() -> void:
	print("Server disconnected!")
	is_connected = false
	players.clear()
	emit_signal("server_disconnected")
	emit_signal("players_updated")

# Called by clients to register with the server
@rpc("any_peer", "reliable")
func _register_player_on_server(peer_id: int, player_name: String) -> void:
	if not is_host:
		return

	_register_player(peer_id, player_name)

	# Broadcast the new player to all clients
	rpc("_receive_player_data", peer_id, players[peer_id])

	# Send all existing players to the new client
	for existing_id in players.keys():
		if existing_id != peer_id:
			rpc_id(peer_id, "_receive_player_data", existing_id, players[existing_id])

# Called by server to send player data to clients
@rpc("authority", "reliable")
func _receive_player_data(peer_id: int, player_data: Dictionary) -> void:
	players[peer_id] = player_data
	emit_signal("players_updated")
	print("Received player data for peer ", peer_id, ": ", player_data)

func _register_player(peer_id: int, player_name: String) -> void:
	players[peer_id] = {
		"name": player_name,
		"peer_id": peer_id
	}
	emit_signal("players_updated")
	print("Registered player: ", player_name, " (", peer_id, ")")

func set_player_name(new_name: String) -> void:
	local_player_name = new_name

	# Update our name in the players dictionary if connected
	if is_connected and players.has(local_peer_id):
		players[local_peer_id]["name"] = new_name

		# If we're a client, notify the server
		if not is_host:
			rpc_id(1, "_update_player_name", local_peer_id, new_name)
		else:
			# If we're the host, broadcast to all
			rpc("_receive_player_name_update", local_peer_id, new_name)

@rpc("any_peer", "reliable")
func _update_player_name(peer_id: int, new_name: String) -> void:
	if not is_host:
		return

	if players.has(peer_id):
		players[peer_id]["name"] = new_name
		# Broadcast to all clients
		rpc("_receive_player_name_update", peer_id, new_name)

@rpc("authority", "reliable")
func _receive_player_name_update(peer_id: int, new_name: String) -> void:
	if players.has(peer_id):
		players[peer_id]["name"] = new_name
		emit_signal("players_updated")

func get_players() -> Dictionary:
	return players

func get_player_count() -> int:
	return players.size()

func is_server() -> bool:
	return is_host

func get_local_peer_id() -> int:
	return local_peer_id
