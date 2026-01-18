extends Node3D

## Cloud Controller - Manages cloud movement and spawning
## Optimized for Raspberry Pi 5

@export_group("Wind Settings")
@export var wind_direction: Vector3 = Vector3(1.0, 0.0, 0.3).normalized()
@export var wind_speed: float = 15.0
@export var wind_variation: float = 0.2  # Random speed variation per cloud

@export_group("Cloud Bounds")
@export var cloud_area_size: Vector2 = Vector2(1200, 1200)  # X and Z extent
@export var min_altitude: float = 80.0
@export var max_altitude: float = 180.0

@export_group("Cloud Generation")
@export var cloud_count: int = 12
@export var min_cloud_scale: float = 0.8
@export var max_cloud_scale: float = 1.4

# Cloud material
var cloud_material: ShaderMaterial
var clouds: Array[Node3D] = []
var cloud_speeds: Array[float] = []

# Reference to weather manager for wind speed updates
var weather_manager: Node = null

func _ready() -> void:
	# Load cloud shader
	setup_cloud_material()

	# Get existing clouds from Terrain/Clouds
	var clouds_parent = get_node_or_null("../Terrain/Clouds")
	if clouds_parent:
		for child in clouds_parent.get_children():
			if child is Node3D:
				clouds.append(child)
				# Assign random speed variation
				cloud_speeds.append(randf_range(1.0 - wind_variation, 1.0 + wind_variation))
				# Apply cloud material to all mesh children
				apply_material_to_cloud(child)

	# Generate additional clouds if needed
	if clouds.size() < cloud_count:
		generate_additional_clouds(cloud_count - clouds.size())

	# Try to find weather manager
	weather_manager = get_node_or_null("../WeatherManager")

	print("Cloud Controller: Managing %d clouds" % clouds.size())

func setup_cloud_material() -> void:
	var shader = load("res://shaders/cloud.gdshader")
	if shader:
		cloud_material = ShaderMaterial.new()
		cloud_material.shader = shader
		# Default values set in shader
	else:
		print("WARNING: Cloud shader not found!")

func apply_material_to_cloud(cloud_node: Node3D) -> void:
	if not cloud_material:
		return

	# Apply to all MeshInstance3D children
	for child in cloud_node.get_children():
		if child is MeshInstance3D:
			child.material_override = cloud_material

func generate_additional_clouds(count: int) -> void:
	var clouds_parent = get_node_or_null("../Terrain/Clouds")
	if not clouds_parent:
		# Create clouds parent if it doesn't exist
		clouds_parent = Node3D.new()
		clouds_parent.name = "Clouds"
		get_node("../Terrain").add_child(clouds_parent)

	for i in range(count):
		var cloud = create_cloud()
		clouds_parent.add_child(cloud)

		# Random position within bounds
		var pos = Vector3(
			randf_range(-cloud_area_size.x / 2, cloud_area_size.x / 2),
			randf_range(min_altitude, max_altitude),
			randf_range(-cloud_area_size.y / 2, cloud_area_size.y / 2)
		)
		cloud.global_position = pos

		clouds.append(cloud)
		cloud_speeds.append(randf_range(1.0 - wind_variation, 1.0 + wind_variation))

func create_cloud() -> Node3D:
	var cloud = Node3D.new()
	cloud.name = "Cloud"

	# Random scale
	var scale_factor = randf_range(min_cloud_scale, max_cloud_scale)
	cloud.scale = Vector3.ONE * scale_factor

	# Create 2-4 sphere parts for varied shape
	var part_count = randi_range(2, 4)
	for i in range(part_count):
		var mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "Part%d" % (i + 1)

		var sphere = SphereMesh.new()
		sphere.radius = randf_range(15.0, 25.0)
		sphere.height = sphere.radius * randf_range(0.5, 0.8)  # Flattened
		sphere.radial_segments = 12  # Low poly for performance
		sphere.rings = 6
		mesh_instance.mesh = sphere

		if cloud_material:
			mesh_instance.material_override = cloud_material

		# Offset from center
		if i > 0:
			mesh_instance.position = Vector3(
				randf_range(-20, 20),
				randf_range(-5, 5),
				randf_range(-15, 15)
			)

		cloud.add_child(mesh_instance)

	return cloud

func _process(delta: float) -> void:
	# Get current wind speed (from weather manager if available)
	var current_wind = wind_speed
	if weather_manager and weather_manager.has_method("get_wind_speed"):
		current_wind = weather_manager.get_wind_speed()

	# Move all clouds
	for i in range(clouds.size()):
		var cloud = clouds[i]
		if not is_instance_valid(cloud):
			continue

		# Move cloud based on wind
		var speed = current_wind * cloud_speeds[i]
		cloud.global_position += wind_direction * speed * delta

		# Wrap clouds when they go out of bounds
		wrap_cloud(cloud)

func wrap_cloud(cloud: Node3D) -> void:
	var pos = cloud.global_position
	var half_x = cloud_area_size.x / 2
	var half_z = cloud_area_size.y / 2

	# Wrap X
	if pos.x > half_x:
		pos.x = -half_x
	elif pos.x < -half_x:
		pos.x = half_x

	# Wrap Z
	if pos.z > half_z:
		pos.z = -half_z
	elif pos.z < -half_z:
		pos.z = half_z

	cloud.global_position = pos

func set_wind_speed(speed: float) -> void:
	wind_speed = speed

func set_wind_direction(direction: Vector3) -> void:
	wind_direction = direction.normalized()

## Called by weather manager to update cloud appearance
func set_cloud_brightness(brightness: float) -> void:
	if cloud_material:
		cloud_material.set_shader_parameter("brightness", brightness)

func set_cloud_color(color: Color) -> void:
	if cloud_material:
		cloud_material.set_shader_parameter("cloud_color", color)
