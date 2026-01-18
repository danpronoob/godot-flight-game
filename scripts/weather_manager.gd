extends Node

## Weather Manager - Controls weather states and environment parameters
## Optimized for Raspberry Pi 5

enum WeatherState { CLEAR, CLOUDY, FOGGY, RAINY }

@export_group("Weather Settings")
@export var current_weather: WeatherState = WeatherState.CLEAR
@export var transition_duration: float = 5.0  # Seconds to transition between weather
@export var auto_weather_change: bool = false
@export var weather_change_interval: float = 60.0  # Seconds between random weather changes

@export_group("Debug")
@export var debug_weather_key: bool = true  # Press N to cycle weather

# Weather parameter presets - uses MULTIPLIERS so time_manager can apply them
# fog_density_mult: multiplier for base fog density
# ambient_mult: multiplier for ambient energy
# sun_mult: multiplier for sun energy
# sky_darken: 0.0-1.0, how much to darken sky colors toward gray
const WEATHER_PARAMS = {
	WeatherState.CLEAR: {
		"fog_density_mult": 1.0,
		"ambient_mult": 1.0,
		"sun_mult": 1.0,
		"sky_darken": 0.0,
		"wind_speed": 15.0,
		"cloud_brightness": 1.0,
		"cloud_color": Color(1.0, 1.0, 1.0, 0.85)
	},
	WeatherState.CLOUDY: {
		"fog_density_mult": 2.0,
		"ambient_mult": 0.75,
		"sun_mult": 0.6,
		"sky_darken": 0.25,
		"wind_speed": 10.0,
		"cloud_brightness": 0.85,
		"cloud_color": Color(0.9, 0.9, 0.95, 0.9)
	},
	WeatherState.FOGGY: {
		"fog_density_mult": 8.0,
		"ambient_mult": 0.6,
		"sun_mult": 0.4,
		"sky_darken": 0.4,
		"wind_speed": 5.0,
		"cloud_brightness": 0.7,
		"cloud_color": Color(0.8, 0.8, 0.85, 0.95)
	},
	WeatherState.RAINY: {
		"fog_density_mult": 4.0,
		"ambient_mult": 0.5,
		"sun_mult": 0.25,
		"sky_darken": 0.5,
		"wind_speed": 20.0,
		"cloud_brightness": 0.6,
		"cloud_color": Color(0.6, 0.6, 0.65, 0.95)
	}
}

# References
var world_environment: WorldEnvironment
var sun_light: DirectionalLight3D
var cloud_controller: Node3D
var camera: Camera3D

# Rain system
var rain_particles: GPUParticles3D
var rain_enabled: bool = false

# Transition state
var is_transitioning: bool = false
var transition_progress: float = 0.0
var source_params: Dictionary = {}
var target_params: Dictionary = {}
var target_weather: WeatherState

# Current interpolated values (weather modifiers for time_manager)
var current_wind_speed: float = 15.0
var current_fog_density_mult: float = 1.0
var current_ambient_mult: float = 1.0
var current_sun_mult: float = 1.0
var current_sky_darken: float = 0.0

# Weather change timer
var weather_timer: float = 0.0

func _ready() -> void:
	# Find environment nodes
	world_environment = get_node_or_null("../WorldEnvironment")
	sun_light = get_node_or_null("../DirectionalLight3D")
	cloud_controller = get_node_or_null("../CloudController")
	camera = get_node_or_null("../Plane/ChaseCam")

	if not world_environment:
		print("WARNING: WeatherManager could not find WorldEnvironment!")
	if not sun_light:
		print("WARNING: WeatherManager could not find DirectionalLight3D!")

	# Create rain particle system
	create_rain_system()

	# Apply initial weather
	apply_weather_instant(current_weather)

	print("Weather Manager initialized - Current: %s" % WeatherState.keys()[current_weather])

func create_rain_system() -> void:
	# Create GPU particles for rain
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "RainParticles"
	rain_particles.amount = 2000  # Moderate amount for Pi performance
	rain_particles.lifetime = 2.0
	rain_particles.emitting = false
	rain_particles.visibility_aabb = AABB(Vector3(-100, -50, -100), Vector3(200, 100, 200))

	# Create particle material
	var material = ParticleProcessMaterial.new()
	material.direction = Vector3(0.1, -1, 0)  # Slight angle for wind effect
	material.spread = 5.0
	material.initial_velocity_min = 40.0
	material.initial_velocity_max = 60.0
	material.gravity = Vector3(2, -80, 1)  # Fast falling rain with slight wind

	# Emission shape - box above player
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(80, 5, 80)  # Wide area above

	rain_particles.process_material = material

	# Create rain drop mesh (simple stretched quad/line)
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.05, 1.5, 0.05)  # Thin vertical streaks
	rain_particles.draw_pass_1 = mesh

	# Rain material - semi-transparent white/blue
	var rain_mat = StandardMaterial3D.new()
	rain_mat.albedo_color = Color(0.7, 0.8, 0.95, 0.4)
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_particles.material_override = rain_mat

	add_child(rain_particles)
	print("Rain system created")

func _process(delta: float) -> void:
	# Update rain position to follow active camera
	if rain_particles and rain_enabled:
		var active_cam = get_viewport().get_camera_3d()
		if active_cam:
			rain_particles.global_position = active_cam.global_position + Vector3(0, 40, 0)

	# Handle weather transition
	if is_transitioning:
		transition_progress += delta / transition_duration
		if transition_progress >= 1.0:
			transition_progress = 1.0
			is_transitioning = false
			current_weather = target_weather
			print("Weather: %s" % WeatherState.keys()[current_weather])

		apply_interpolated_params()

	# Auto weather change
	if auto_weather_change:
		weather_timer += delta
		if weather_timer >= weather_change_interval:
			weather_timer = 0.0
			set_random_weather()

func _input(event: InputEvent) -> void:
	# Debug: Press N to cycle through weather states
	if debug_weather_key and event.is_action_pressed("ui_page_down"):  # N key fallback
		cycle_weather()

func _unhandled_key_input(event: InputEvent) -> void:
	# Press N to cycle weather
	if debug_weather_key and event is InputEventKey and event.pressed:
		if event.keycode == KEY_N:
			cycle_weather()

func cycle_weather() -> void:
	var next_weather = (current_weather + 1) % WeatherState.size()
	if is_transitioning:
		next_weather = (target_weather + 1) % WeatherState.size()
	transition_to_weather(next_weather as WeatherState)
	print("Cycling weather to: %s" % WeatherState.keys()[next_weather])

func set_random_weather() -> void:
	var available = WeatherState.values()
	available.erase(current_weather)
	if available.size() > 0:
		var random_weather = available[randi() % available.size()]
		transition_to_weather(random_weather as WeatherState)

func transition_to_weather(weather: WeatherState) -> void:
	if weather == current_weather and not is_transitioning:
		return

	# Store source parameters (current state)
	source_params = get_current_params()
	target_params = WEATHER_PARAMS[weather]
	target_weather = weather
	transition_progress = 0.0
	is_transitioning = true

	# Enable/disable rain based on target weather
	set_rain_enabled(weather == WeatherState.RAINY)

	print("Starting weather transition: %s -> %s" % [
		WeatherState.keys()[current_weather],
		WeatherState.keys()[weather]
	])

func apply_weather_instant(weather: WeatherState) -> void:
	var params = WEATHER_PARAMS[weather]
	apply_params(params)
	current_weather = weather
	set_rain_enabled(weather == WeatherState.RAINY)

func set_rain_enabled(enabled: bool) -> void:
	rain_enabled = enabled
	if rain_particles:
		rain_particles.emitting = enabled
		if enabled:
			print("Rain started")
		else:
			print("Rain stopped")

func get_current_params() -> Dictionary:
	# Return current interpolated modifier values
	var params = {}
	params["fog_density_mult"] = current_fog_density_mult
	params["ambient_mult"] = current_ambient_mult
	params["sun_mult"] = current_sun_mult
	params["sky_darken"] = current_sky_darken
	params["wind_speed"] = current_wind_speed
	params["cloud_brightness"] = WEATHER_PARAMS[current_weather].get("cloud_brightness", 1.0)
	params["cloud_color"] = WEATHER_PARAMS[current_weather].get("cloud_color", Color.WHITE)
	return params

func apply_interpolated_params() -> void:
	var params = {}

	for key in target_params.keys():
		var source_val = source_params.get(key, target_params[key])
		var target_val = target_params[key]

		if source_val is float:
			params[key] = lerpf(source_val, target_val, transition_progress)
		elif source_val is Color:
			params[key] = source_val.lerp(target_val, transition_progress)
		else:
			params[key] = target_val

	apply_params(params)

func apply_params(params: Dictionary) -> void:
	# Store weather modifiers (time_manager will apply these)
	if params.has("fog_density_mult"):
		current_fog_density_mult = params["fog_density_mult"]
	if params.has("ambient_mult"):
		current_ambient_mult = params["ambient_mult"]
	if params.has("sun_mult"):
		current_sun_mult = params["sun_mult"]
	if params.has("sky_darken"):
		current_sky_darken = params["sky_darken"]
	if params.has("wind_speed"):
		current_wind_speed = params["wind_speed"]

	# Update cloud controller (weather still controls clouds directly)
	if cloud_controller:
		if params.has("cloud_brightness"):
			cloud_controller.set_cloud_brightness(params["cloud_brightness"])
		if params.has("cloud_color"):
			cloud_controller.set_cloud_color(params["cloud_color"])

## Public API for other scripts
func get_wind_speed() -> float:
	return current_wind_speed

func get_fog_density_mult() -> float:
	return current_fog_density_mult

func get_ambient_mult() -> float:
	return current_ambient_mult

func get_sun_mult() -> float:
	return current_sun_mult

func get_sky_darken() -> float:
	return current_sky_darken

func get_current_weather() -> WeatherState:
	return current_weather

func get_weather_name() -> String:
	return WeatherState.keys()[current_weather]

func is_rainy() -> bool:
	return current_weather == WeatherState.RAINY or target_weather == WeatherState.RAINY

func is_foggy() -> bool:
	return current_weather == WeatherState.FOGGY or target_weather == WeatherState.FOGGY
