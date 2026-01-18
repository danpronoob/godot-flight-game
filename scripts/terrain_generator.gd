extends Node3D

## Procedural terrain generator using multi-layered noise (FBM)
## Optimized for Raspberry Pi 5

@export_group("Terrain Size")
@export var terrain_size: Vector2 = Vector2(4000, 4000)
@export var mesh_subdivisions: int = 200  # 200x200 = 40K vertices

@export_group("Height Settings")
@export var max_height: float = 120.0
@export var base_height: float = 0.0

@export_group("Mountain Zones")
@export var mountain_zone_enabled: bool = true
@export var mountain_zone_centers: Array[Vector2] = [Vector2(800, 800), Vector2(-800, -800), Vector2(800, -800), Vector2(-800, 800)]
@export var mountain_zone_radius: float = 600.0
@export var mountain_zone_multiplier: float = 1.8

@export_group("Noise Layer 1 - Mountains")
@export var layer1_frequency: float = 0.0008
@export var layer1_amplitude: float = 1.0

@export_group("Noise Layer 2 - Hills")
@export var layer2_frequency: float = 0.003
@export var layer2_amplitude: float = 0.4

@export_group("Noise Layer 3 - Detail")
@export var layer3_frequency: float = 0.012
@export var layer3_amplitude: float = 0.15

@export_group("Runway Flat Zone")
@export var runway_center: Vector2 = Vector2(0, 0)
@export var runway_half_size: Vector2 = Vector2(25, 130)
@export var runway_falloff: float = 100.0
@export var runway_height: float = 1.0

@export_group("Lake Depression")
@export var lake_center: Vector2 = Vector2(-200, 200)
@export var lake_radius: float = 220.0
@export var lake_depth: float = 10.0

@export var noise_seed: int = 42

# Internal references
var noise: FastNoiseLite
var terrain_mesh_instance: MeshInstance3D
var terrain_body: StaticBody3D
var terrain_material: Material

func _ready() -> void:
	setup_noise()
	generate_terrain()

func setup_noise() -> void:
	noise = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE  # We'll do FBM manually for control

func generate_terrain() -> void:
	print("Generating terrain...")
	var start_time = Time.get_ticks_msec()

	# Create mesh instance
	terrain_mesh_instance = MeshInstance3D.new()
	terrain_mesh_instance.name = "TerrainMesh"
	add_child(terrain_mesh_instance)

	# Generate the terrain mesh
	var mesh = generate_terrain_mesh()
	terrain_mesh_instance.mesh = mesh

	# Apply terrain shader material
	setup_material()
	terrain_mesh_instance.material_override = terrain_material

	# Generate collision
	generate_collision()

	var elapsed = Time.get_ticks_msec() - start_time
	print("Terrain generated in %d ms" % elapsed)

	# Debug: Print height at key locations
	print("Height at runway (0,0): ", get_final_height(0, 0))
	print("Height at corner (-1000,-1000): ", get_final_height(-1000, -1000))
	print("Height at lake (-200,200): ", get_final_height(-200, 200))

func generate_terrain_mesh() -> ArrayMesh:
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)

	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()

	var step_x = terrain_size.x / mesh_subdivisions
	var step_z = terrain_size.y / mesh_subdivisions
	var half_x = terrain_size.x / 2.0
	var half_z = terrain_size.y / 2.0

	var vertex_count = (mesh_subdivisions + 1) * (mesh_subdivisions + 1)
	verts.resize(vertex_count)
	uvs.resize(vertex_count)

	# Generate vertices
	var idx = 0
	for z in range(mesh_subdivisions + 1):
		for x in range(mesh_subdivisions + 1):
			var world_x = x * step_x - half_x
			var world_z = z * step_z - half_z

			var height = get_final_height(world_x, world_z)

			verts[idx] = Vector3(world_x, height, world_z)
			uvs[idx] = Vector2(float(x) / mesh_subdivisions, float(z) / mesh_subdivisions)
			idx += 1

	# Generate triangle indices (counter-clockwise winding for correct normals)
	var index_count = mesh_subdivisions * mesh_subdivisions * 6
	indices.resize(index_count)
	idx = 0
	for z in range(mesh_subdivisions):
		for x in range(mesh_subdivisions):
			var i = z * (mesh_subdivisions + 1) + x
			# First triangle (counter-clockwise)
			indices[idx] = i
			indices[idx + 1] = i + 1
			indices[idx + 2] = i + mesh_subdivisions + 1
			# Second triangle (counter-clockwise)
			indices[idx + 3] = i + 1
			indices[idx + 4] = i + mesh_subdivisions + 2
			indices[idx + 5] = i + mesh_subdivisions + 1
			idx += 6

	# Calculate normals
	normals = calculate_normals(verts, indices)

	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	return mesh

func calculate_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals = PackedVector3Array()
	normals.resize(verts.size())

	# Initialize normals to zero
	for i in range(normals.size()):
		normals[i] = Vector3.ZERO

	# Calculate face normals and add to vertices
	for i in range(0, indices.size(), 3):
		var i0 = indices[i]
		var i1 = indices[i + 1]
		var i2 = indices[i + 2]

		var v0 = verts[i0]
		var v1 = verts[i1]
		var v2 = verts[i2]

		var edge1 = v1 - v0
		var edge2 = v2 - v0
		var face_normal = edge1.cross(edge2)

		normals[i0] += face_normal
		normals[i1] += face_normal
		normals[i2] += face_normal

	# Normalize all normals
	for i in range(normals.size()):
		normals[i] = normals[i].normalized()

	return normals

func get_terrain_height(world_x: float, world_z: float) -> float:
	# Multi-layered noise (FBM - Fractal Brownian Motion)
	var height: float = 0.0

	# Layer 1: Large mountains and valleys
	height += noise.get_noise_2d(world_x * layer1_frequency, world_z * layer1_frequency) * layer1_amplitude

	# Layer 2: Medium rolling hills
	height += noise.get_noise_2d(world_x * layer2_frequency + 1000, world_z * layer2_frequency + 1000) * layer2_amplitude

	# Layer 3: Small terrain detail
	height += noise.get_noise_2d(world_x * layer3_frequency + 2000, world_z * layer3_frequency + 2000) * layer3_amplitude

	# Normalize from [-1.55, 1.55] to [0, 1] range
	var total_amplitude = layer1_amplitude + layer2_amplitude + layer3_amplitude
	height = (height / total_amplitude + 1.0) / 2.0

	# Apply mountain zone multiplier
	var zone_mult = get_mountain_zone_multiplier(world_x, world_z)
	height = height * zone_mult

	return base_height + height * max_height

func get_mountain_zone_multiplier(world_x: float, world_z: float) -> float:
	if not mountain_zone_enabled:
		return 1.0

	var max_influence: float = 0.0
	var pos = Vector2(world_x, world_z)

	for center in mountain_zone_centers:
		var dist = pos.distance_to(center)
		if dist < mountain_zone_radius:
			# Smooth falloff from center
			var influence = 1.0 - (dist / mountain_zone_radius)
			influence = influence * influence  # Quadratic falloff
			max_influence = max(max_influence, influence)

	# Interpolate between 1.0 and mountain_zone_multiplier
	return 1.0 + max_influence * (mountain_zone_multiplier - 1.0)

func apply_runway_mask(world_x: float, world_z: float, terrain_height: float) -> float:
	# Calculate distance from runway center (rectangular)
	var dx = abs(world_x - runway_center.x)
	var dz = abs(world_z - runway_center.y)

	# Distance from runway edge
	var dist_x = max(0, dx - runway_half_size.x)
	var dist_z = max(0, dz - runway_half_size.y)
	var dist_from_runway = sqrt(dist_x * dist_x + dist_z * dist_z)

	# Smooth blend (0 = on runway, 1 = full terrain)
	var blend = smoothstep(0.0, runway_falloff, dist_from_runway)

	return lerpf(runway_height, terrain_height, blend)

func apply_lake_depression(world_x: float, world_z: float, height: float) -> float:
	var dist = Vector2(world_x, world_z).distance_to(lake_center)
	if dist < lake_radius:
		var factor = 1.0 - (dist / lake_radius)
		factor = factor * factor  # Quadratic falloff for natural bowl shape
		height -= lake_depth * factor
	return max(height, 0.2)  # Keep slightly above water level

func get_final_height(world_x: float, world_z: float) -> float:
	var height = get_terrain_height(world_x, world_z)
	height = apply_lake_depression(world_x, world_z, height)
	height = apply_runway_mask(world_x, world_z, height)
	return height

func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func setup_material() -> void:
	var shader = load("res://shaders/terrain.gdshader")
	if shader:
		terrain_material = ShaderMaterial.new()
		terrain_material.shader = shader
		terrain_material.set_shader_parameter("max_height", max_height)
		print("Terrain shader loaded successfully")
	else:
		# Fallback to simple material if shader fails
		print("WARNING: Terrain shader not found, using fallback material")
		var fallback = StandardMaterial3D.new()
		fallback.albedo_color = Color(0.3, 0.5, 0.2)  # Green
		fallback.roughness = 0.9
		terrain_material = fallback

func generate_collision() -> void:
	# Create static body for collision
	terrain_body = StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	terrain_body.collision_layer = 1
	terrain_body.collision_mask = 1
	add_child(terrain_body)

	# Generate collision shape directly from mesh vertices
	var shape = ConcavePolygonShape3D.new()
	var mesh = terrain_mesh_instance.mesh
	if mesh:
		var faces = mesh.get_faces()
		if faces.size() > 0:
			shape.set_faces(faces)
			var collision_shape = CollisionShape3D.new()
			collision_shape.shape = shape
			terrain_body.add_child(collision_shape)
			print("Terrain collision generated with %d faces" % (faces.size() / 3))
		else:
			print("ERROR: No faces in terrain mesh!")
	else:
		print("ERROR: No mesh to generate collision from!")

## Public function for other scripts to query terrain height
func get_height_at_position(world_pos: Vector3) -> float:
	return get_final_height(world_pos.x, world_pos.z)

## Get height for placing objects on terrain
func get_height_at_xz(x: float, z: float) -> float:
	return get_final_height(x, z)
