extends Control

## Lobby UI Controller
## Handles host/join interface and player list display

signal game_started()
signal lobby_closed()

@onready var host_join_panel: Control = $HostJoinPanel
@onready var lobby_panel: Control = $LobbyPanel

# Host/Join panel elements
@onready var player_name_input: LineEdit = $HostJoinPanel/VBoxContainer/PlayerNameInput
@onready var ip_input: LineEdit = $HostJoinPanel/VBoxContainer/IPContainer/IPInput
@onready var port_input: LineEdit = $HostJoinPanel/VBoxContainer/PortContainer/PortInput
@onready var host_button: Button = $HostJoinPanel/VBoxContainer/ButtonContainer/HostButton
@onready var join_button: Button = $HostJoinPanel/VBoxContainer/ButtonContainer/JoinButton
@onready var close_button: Button = $HostJoinPanel/VBoxContainer/CloseButton
@onready var status_label: Label = $HostJoinPanel/VBoxContainer/StatusLabel

# Lobby panel elements
@onready var lobby_title: Label = $LobbyPanel/VBoxContainer/TitleLabel
@onready var player_list: ItemList = $LobbyPanel/VBoxContainer/PlayerList
@onready var start_button: Button = $LobbyPanel/VBoxContainer/ButtonContainer/StartButton
@onready var leave_button: Button = $LobbyPanel/VBoxContainer/ButtonContainer/LeaveButton

var network_manager: Node = null

func _ready() -> void:
	# Get network manager autoload
	network_manager = get_node_or_null("/root/NetworkManager")
	if not network_manager:
		push_error("NetworkManager autoload not found!")
		return

	# Connect network signals
	network_manager.connection_succeeded.connect(_on_connection_succeeded)
	network_manager.connection_failed.connect(_on_connection_failed)
	network_manager.server_disconnected.connect(_on_server_disconnected)
	network_manager.players_updated.connect(_on_players_updated)

	# Connect UI signals
	host_button.pressed.connect(_on_host_pressed)
	join_button.pressed.connect(_on_join_pressed)
	close_button.pressed.connect(_on_close_pressed)
	start_button.pressed.connect(_on_start_pressed)
	leave_button.pressed.connect(_on_leave_pressed)

	# Set defaults
	player_name_input.text = "Player"
	ip_input.text = "127.0.0.1"
	port_input.text = "7777"

	# Show host/join panel first
	_show_host_join_panel()

func _show_host_join_panel() -> void:
	host_join_panel.visible = true
	lobby_panel.visible = false
	status_label.text = ""

func _show_lobby_panel() -> void:
	host_join_panel.visible = false
	lobby_panel.visible = true

	# Update title based on host/client
	if network_manager.is_server():
		lobby_title.text = "Hosting Game"
		start_button.visible = true
	else:
		lobby_title.text = "Connected to Server"
		start_button.visible = false

	_update_player_list()

func _update_player_list() -> void:
	player_list.clear()

	var players = network_manager.get_players()
	for peer_id in players.keys():
		var player_data = players[peer_id]
		var name = player_data.get("name", "Unknown")
		var is_host = peer_id == 1
		var is_local = peer_id == network_manager.get_local_peer_id()

		var display_text = name
		if is_host:
			display_text += " (Host)"
		if is_local:
			display_text += " (You)"

		player_list.add_item(display_text)

func _on_host_pressed() -> void:
	var player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Host"

	var port = int(port_input.text) if port_input.text.is_valid_int() else 7777

	network_manager.set_player_name(player_name)
	status_label.text = "Starting server..."

	var error = network_manager.host_game(port)
	if error != OK:
		status_label.text = "Failed to start server! Error: " + str(error)
	# Success handled in _on_connection_succeeded

func _on_join_pressed() -> void:
	var player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Player"

	var ip = ip_input.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"

	var port = int(port_input.text) if port_input.text.is_valid_int() else 7777

	network_manager.set_player_name(player_name)
	status_label.text = "Connecting to " + ip + ":" + str(port) + "..."

	var error = network_manager.join_game(ip, port)
	if error != OK:
		status_label.text = "Failed to connect! Error: " + str(error)
	# Success handled in _on_connection_succeeded

func _on_close_pressed() -> void:
	emit_signal("lobby_closed")
	hide()

func _on_start_pressed() -> void:
	if not network_manager.is_server():
		return

	# Notify all clients to start the game
	rpc("_start_game_for_all")
	_start_game_for_all()

@rpc("authority", "reliable", "call_local")
func _start_game_for_all() -> void:
	emit_signal("game_started")
	hide()

func _on_leave_pressed() -> void:
	network_manager.disconnect_from_game()
	_show_host_join_panel()
	status_label.text = "Disconnected"

func _on_connection_succeeded() -> void:
	status_label.text = "Connected!"
	_show_lobby_panel()

func _on_connection_failed() -> void:
	status_label.text = "Connection failed! Check IP and port."

func _on_server_disconnected() -> void:
	status_label.text = "Server disconnected!"
	_show_host_join_panel()

func _on_players_updated() -> void:
	_update_player_list()

func show_lobby() -> void:
	show()
	if network_manager.is_connected:
		_show_lobby_panel()
	else:
		_show_host_join_panel()
