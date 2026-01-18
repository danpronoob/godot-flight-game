extends Node3D

## Obstacle Spawner - Procedurally places rocks and mountain peaks
## Optimized for Raspberry Pi 5 with low-poly meshes

@export_group("Rock Settings")
@export var rock_count: int = 20
@export var rock_min_size: float = 5.0
@export var rock_max_size: float = 20.0

@export_group("Mountain Peak Settings")
@export var peak_count: int = 4
@export var peak_height: float = 60.0
@export var peak_radius: float = 40.0

@export_group("Exclusion Zones")
@export var runway_exclusion_radius: float = 250.0
@export var lake_center: Vector2 = Vector2(-200, 200)
@export var lake_exclusion_radius: float = 300.0

@export_group("Spawn Area")
@export var spawn_radius: float = 1500.0
@export var spawn_seed: int = 12345

# Materials
var rock_material: StandardMaterial3D
var peak_material: StandardMaterial3D

# Reference to terrain
var terrain: Node3D

func _ready() -> void:
	# Get terrain reference
	terrain = get_node_or_null("../Ground")

	# Create materials
	setup_materials()

	# Spawn obstacles
	var rng = RandomNumberGenerator.new()
	rng.seed = spawn_seed

	spawn_mountain_peaks(rng)
	spawn_rocks(rng)

	print("Obstacles spawned: %d rocks, %d peaks" % [rock_count, peak_count])

func setup_materials() -> void:
	# Rock material - grey stone
	rock_material = StandardMaterial3D.new()
	rock_material.albedo_color = Color(0.45, 0.42, 0.38)
	rock_material.roughness = 0.9
	rock_material.metallic = 0.0

	# Peak material - darker rock with snow hints
	peak_material = StandardMaterial3D.new()
	peak_material.albedo_color = Color(0.5, 0.48, 0.45)
	peak_material.roughness = 0.85
	peak_material.metallic = 0.0

func spawn_rocks(rng: RandomNumberGenerator) -> void:
	for i in range(rock_count):
		var pos = get_valid_spawn_position(rng)
		if pos == Vector3.ZERO:
			continue

		var size = rng.randf_range(rock_min_size, rock_max_size)
		create_rock(pos, size, rng)

func spawn_mountain_peaks(rng: RandomNumberGenerator) -> void:
	# Place peaks at the 4 corners of the map (mountain zones)
	var peak_positions = [
		Vector2(800, 800),
		Vector2(-800, -800),
		Vector2(800, -800),
		Vector2(-800, 800)
	]

	for i in range(min(peak_count, peak_positions.size())):
		var pos_2d = peak_positions[i]
		# Add some randomness
		pos_2d.x += rng.randf_range(-100, 100)
		pos_2d.y += rng.randf_range(-100, 100)

		var terrain_height = get_terrain_height(pos_2d.x, pos_2d.y)
		var pos = Vector3(pos_2d.x, terrain_height, pos_2d.y)

		create_mountain_peak(pos, peak_height, peak_radius)

func get_valid_spawn_position(rng: RandomNumberGenerator) -> Vector3:
	# Try to find a valid position
	for _attempt in range(20):
		var angle = rng.randf() * TAU
		var dist = rng.randf_range(300, spawn_radius)

		var x = cos(angle) * dist
		var z = sin(angle) * dist

		# Check exclusion zones
		if not is_valid_location(x, z):
			continue

		var terrain_height = get_terrain_height(x, z)
		return Vector3(x, terrain_height, z)

	return Vector3.ZERO

func is_valid_location(x: float, z: float) -> bool:
	# Check runway exclusion
	var dist_to_runway = Vector2(x, z).length()
	if dist_to_runway < runway_exclusion_radius:
		return false

	# Check lake exclusion
	var dist_to_lake = Vector2(x - lake_center.x, z - lake_center.y).length()
	if dist_to_lake < lake_exclusion_radius:
		return false

	return true

func get_terrain_height(x: float, z: float) -> float:
	if terrain and terrain.has_method("get_height_at_xz"):
		return terrain.get_height_at_xz(x, z)
	return 0.0

func create_rock(pos: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	# Create static body for collision
	var rock_body = StaticBody3D.new()
	rock_body.name = "Rock"
	add_child(rock_body)
	rock_body.global_position = pos

	# Create mesh
	var mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = generate_rock_mesh(size, rng)
	mesh_instance.material_override = rock_material
	rock_body.add_child(mesh_instance)

	# Create collision shape (simple sphere approximation)
	var collision = CollisionShape3D.new()
	var shape = SphereShape3D.new()
	shape.radius = size * 0.6
	collision.shape = shape
	collision.position.y = size * 0.3
	rock_body.add_child(collision)

func generate_rock_mesh(size: float, rng: RandomNumberGenerator) -> ArrayMesh:
	# Generate a low-poly rock using distorted octahedron
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)

	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()

	# Base octahedron vertices
	var base_verts = [
		Vector3(0, size, 0),       # Top
		Vector3(size, 0, 0),       # Right
		Vector3(0, 0, size),       # Front
		Vector3(-size, 0, 0),      # Left
		Vector3(0, 0, -size),      # Back
		Vector3(0, -size * 0.3, 0) # Bottom (flattened)
	]

	# Distort vertices for natural look
	for i in range(base_verts.size()):
		var v = base_verts[i]
		if i > 0 and i < 5:  # Don't distort top/bottom much
			v.x += rng.randf_range(-size * 0.3, size * 0.3)
			v.y += rng.randf_range(-size * 0.2, size * 0.2)
			v.z += rng.randf_range(-size * 0.3, size * 0.3)
		base_verts[i] = v

	# Octahedron faces (8 triangles)
	var faces = [
		[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 1],  # Top 4
		[5, 2, 1], [5, 3, 2], [5, 4, 3], [5, 1, 4]   # Bottom 4
	]

	# Build mesh
	for face in faces:
		var v0 = base_verts[face[0]]
		var v1 = base_verts[face[1]]
		var v2 = base_verts[face[2]]

		# Calculate face normal
		var normal = (v1 - v0).cross(v2 - v0).normalized()

		var idx = verts.size()
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)
		indices.append(idx)
		indices.append(idx + 1)
		indices.append(idx + 2)

	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func create_mountain_peak(pos: Vector3, height: float, radius: float) -> void:
	# Create static body
	var peak_body = StaticBody3D.new()
	peak_body.name = "MountainPeak"
	add_child(peak_body)
	peak_body.global_position = pos

	# Create cone mesh for the peak
	var mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = generate_peak_mesh(height, radius)
	mesh_instance.material_override = peak_material
	peak_body.add_child(mesh_instance)

	# Create collision (cylinder approximation)
	var collision = CollisionShape3D.new()
	var shape = CylinderShape3D.new()
	shape.height = height
	shape.radius = radius * 0.7
	collision.shape = shape
	collision.position.y = height * 0.5
	peak_body.add_child(collision)

func generate_peak_mesh(height: float, radius: float) -> ArrayMesh:
	# Generate a low-poly cone/pyramid for mountain peak
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)

	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()

	var segments = 6  # Hexagonal base for low-poly look
	var apex = Vector3(0, height, 0)

	# Generate base vertices
	var base_verts: Array[Vector3] = []
	for i in range(segments):
		var angle = float(i) / segments * TAU
		var x = cos(angle) * radius
		var z = sin(angle) * radius
		base_verts.append(Vector3(x, 0, z))

	# Generate side faces
	for i in range(segments):
		var v0 = apex
		var v1 = base_verts[i]
		var v2 = base_verts[(i + 1) % segments]

		var normal = (v1 - v0).cross(v2 - v0).normalized()

		var idx = verts.size()
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)
		indices.append(idx)
		indices.append(idx + 1)
		indices.append(idx + 2)

	# Generate base (fan from center)
	var base_center = Vector3(0, 0, 0)
	var base_normal = Vector3(0, -1, 0)
	for i in range(segments):
		var v0 = base_center
		var v1 = base_verts[(i + 1) % segments]
		var v2 = base_verts[i]

		var idx = verts.size()
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
		normals.append(base_normal)
		normals.append(base_normal)
		normals.append(base_normal)
		indices.append(idx)
		indices.append(idx + 1)
		indices.append(idx + 2)

	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
