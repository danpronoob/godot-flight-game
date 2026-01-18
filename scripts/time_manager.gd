extends Node

## Time Manager - Controls day/night cycle with sun rotation and sky colors
## Optimized for Raspberry Pi 5

@export_group("Time Settings")
@export var current_time: float = 12.0  # 0-24 hours (start at noon)
@export var day_length_minutes: float = 5.0  # Real minutes per game day
@export var time_paused: bool = false

@export_group("Debug")
@export var debug_time_controls: bool = true  # T to speed up, Y to slow

# Time speed multipliers for testing
var speed_multiplier: float = 1.0
const SPEED_OPTIONS = [1.0, 5.0, 20.0, 100.0]
var current_speed_index: int = 0

# Time presets for sky colors (4 key times, interpolate between them)
const TIME_PRESETS = {
	0.0: {  # Midnight
		"sky_top": Color(0.02, 0.02, 0.08),
		"sky_horizon": Color(0.05, 0.05, 0.12),
		"ground_horizon": Color(0.02, 0.03, 0.05),
		"ambient_energy": 0.15,
		"sun_energy": 0.0,
		"fog_color": Color(0.03, 0.03, 0.08),
		"fog_density": 0.0003
	},
	6.0: {  # Sunrise
		"sky_top": Color(0.35, 0.35, 0.55),
		"sky_horizon": Color(0.95, 0.6, 0.35),
		"ground_horizon": Color(0.3, 0.25, 0.2),
		"ambient_energy": 0.45,
		"sun_energy": 0.7,
		"fog_color": Color(0.85, 0.6, 0.45),
		"fog_density": 0.0004
	},
	12.0: {  # Noon
		"sky_top": Color(0.3, 0.5, 0.9),
		"sky_horizon": Color(0.7, 0.8, 1.0),
		"ground_horizon": Color(0.4, 0.5, 0.4),
		"ambient_energy": 0.7,
		"sun_energy": 1.3,
		"fog_color": Color(0.7, 0.8, 0.9),
		"fog_density": 0.0004
	},
	18.0: {  # Sunset
		"sky_top": Color(0.4, 0.25, 0.35),
		"sky_horizon": Color(0.95, 0.45, 0.25),
		"ground_horizon": Color(0.3, 0.2, 0.15),
		"ambient_energy": 0.45,
		"sun_energy": 0.7,
		"fog_color": Color(0.85, 0.5, 0.35),
		"fog_density": 0.0004
	}
}

# References
var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var world_environment: WorldEnvironment
var sky_material: ProceduralSkyMaterial
var weather_manager: Node

# Signals
signal time_changed(hour: float)
signal day_night_changed(is_night: bool)

var was_night: bool = false

func _ready() -> void:
	# Find scene nodes
	sun_light = get_node_or_null("../DirectionalLight3D")
	moon_light = get_node_or_null("../MoonLight")
	world_environment = get_node_or_null("../WorldEnvironment")
	weather_manager = get_node_or_null("../WeatherManager")

	if world_environment and world_environment.environment:
		var env = world_environment.environment
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			sky_material = env.sky.sky_material

	if not sun_light:
		print("WARNING: TimeManager could not find DirectionalLight3D (sun)!")
	if not sky_material:
		print("WARNING: TimeManager could not find ProceduralSkyMaterial!")
	if not weather_manager:
		print("WARNING: TimeManager could not find WeatherManager!")

	# Apply initial time
	update_time_of_day()

	print("Time Manager initialized - Current time: %.1f:00" % current_time)

func _process(delta: float) -> void:
	if time_paused:
		return

	# Advance time
	# day_length_minutes real minutes = 24 game hours
	# So: hours_per_second = 24 / (day_length_minutes * 60)
	var hours_per_second = 24.0 / (day_length_minutes * 60.0)
	current_time += hours_per_second * delta * speed_multiplier

	# Wrap around at 24 hours
	if current_time >= 24.0:
		current_time -= 24.0

	update_time_of_day()

	# Check for day/night transition
	var is_night_now = is_night()
	if is_night_now != was_night:
		was_night = is_night_now
		emit_signal("day_night_changed", is_night_now)
		if is_night_now:
			print("Night has fallen (%.1f:00)" % current_time)
		else:
			print("Day has begun (%.1f:00)" % current_time)

func _unhandled_key_input(event: InputEvent) -> void:
	if not debug_time_controls:
		return

	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_T:
			# Cycle through speed multipliers
			current_speed_index = (current_speed_index + 1) % SPEED_OPTIONS.size()
			speed_multiplier = SPEED_OPTIONS[current_speed_index]
			print("Time speed: %.0fx" % speed_multiplier)
		elif event.keycode == KEY_Y:
			# Toggle pause or reset to 1x
			if time_paused:
				time_paused = false
				speed_multiplier = 1.0
				current_speed_index = 0
				print("Time resumed (1x)")
			elif speed_multiplier > 1.0:
				speed_multiplier = 1.0
				current_speed_index = 0
				print("Time speed: 1x")
			else:
				time_paused = true
				print("Time paused")

func update_time_of_day() -> void:
	update_sun_rotation()
	update_moon_rotation()
	update_sky_colors()
	emit_signal("time_changed", current_time)

func update_sun_rotation() -> void:
	if not sun_light:
		return

	# Calculate sun pitch based on time
	# Sun rises at 6h (pitch 0), reaches zenith at 12h (pitch 90), sets at 18h (pitch 0)
	# At night (18-6h), sun is below horizon (negative pitch)
	var sun_pitch = get_sun_pitch(current_time)

	# Sun rotates around X axis (east-west arc)
	# Also slight Y rotation for more interesting shadows
	var sun_yaw = 150.0  # Sun direction (degrees)

	sun_light.rotation_degrees = Vector3(-sun_pitch, sun_yaw, 0)

func update_moon_rotation() -> void:
	if not moon_light:
		return

	# Moon is opposite to sun (12 hours offset)
	var moon_time = fmod(current_time + 12.0, 24.0)
	var moon_pitch = get_sun_pitch(moon_time)

	# Moon from different direction
	var moon_yaw = -30.0

	moon_light.rotation_degrees = Vector3(-moon_pitch, moon_yaw, 0)

	# Moon energy based on whether it's above horizon
	var moon_visible = moon_pitch > 0
	moon_light.light_energy = 0.15 if moon_visible else 0.0

func get_sun_pitch(time: float) -> float:
	# Convert 24h time to sun elevation angle
	# 6h = 0° (sunrise), 12h = 90° (noon), 18h = 0° (sunset)
	# Night: sun below horizon (negative)

	# Normalize time to 0-24 range
	time = fmod(time, 24.0)
	if time < 0:
		time += 24.0

	# Calculate angle using sine wave
	# At 6h: angle = 0, at 12h: angle = 90, at 18h: angle = 0
	# At 0h: angle = -90, at 24h: angle = -90
	var hour_offset = time - 6.0  # Hours since sunrise
	var angle_radians = (hour_offset / 12.0) * PI  # 0 at 6h, PI at 18h
	var pitch = sin(angle_radians) * 90.0

	return pitch

func update_sky_colors() -> void:
	var params = get_interpolated_params()

	# Get weather modifiers (defaults if no weather manager)
	var fog_mult: float = 1.0
	var ambient_mult: float = 1.0
	var sun_mult: float = 1.0
	var sky_darken: float = 0.0

	if weather_manager:
		fog_mult = weather_manager.get_fog_density_mult()
		ambient_mult = weather_manager.get_ambient_mult()
		sun_mult = weather_manager.get_sun_mult()
		sky_darken = weather_manager.get_sky_darken()

	# Apply weather darkening to sky colors
	var gray = Color(0.4, 0.4, 0.45)
	var sky_top = params["sky_top"].lerp(gray, sky_darken)
	var sky_horizon = params["sky_horizon"].lerp(gray, sky_darken)
	var ground_horizon = params["ground_horizon"].lerp(gray, sky_darken)

	# Update sky material
	if sky_material:
		sky_material.sky_top_color = sky_top
		sky_material.sky_horizon_color = sky_horizon
		sky_material.ground_horizon_color = ground_horizon

	# Update environment with weather modifiers applied
	if world_environment and world_environment.environment:
		var env = world_environment.environment
		env.ambient_light_energy = params["ambient_energy"] * ambient_mult
		env.fog_light_color = params["fog_color"].lerp(gray, sky_darken * 0.5)
		env.fog_density = params["fog_density"] * fog_mult

	# Update sun energy with weather modifier
	if sun_light:
		# Only apply sun energy when sun is above horizon
		var sun_pitch = get_sun_pitch(current_time)
		if sun_pitch > 0:
			sun_light.light_energy = params["sun_energy"] * sun_mult
		else:
			sun_light.light_energy = 0.0

func get_interpolated_params() -> Dictionary:
	# Find the two presets to interpolate between
	var times = TIME_PRESETS.keys()
	times.sort()

	var prev_time = times[-1] - 24.0  # Wrap around (e.g., 18 becomes -6)
	var next_time = times[0]

	for i in range(times.size()):
		if current_time < times[i]:
			next_time = times[i]
			prev_time = times[i - 1] if i > 0 else times[-1] - 24.0
			break
		elif i == times.size() - 1:
			prev_time = times[i]
			next_time = times[0] + 24.0

	# Calculate interpolation factor
	var range_size = next_time - prev_time
	if range_size <= 0:
		range_size += 24.0

	var adjusted_current = current_time
	if adjusted_current < prev_time:
		adjusted_current += 24.0

	var t = (adjusted_current - prev_time) / range_size
	t = clampf(t, 0.0, 1.0)

	# Smooth interpolation
	t = t * t * (3.0 - 2.0 * t)  # Smoothstep

	# Get preset dictionaries
	var prev_key = fmod(prev_time + 24.0, 24.0)
	var next_key = fmod(next_time, 24.0)
	var prev_params = TIME_PRESETS[prev_key]
	var next_params = TIME_PRESETS[next_key]

	# Interpolate all parameters
	var result = {}
	for key in prev_params.keys():
		var prev_val = prev_params[key]
		var next_val = next_params[key]

		if prev_val is Color:
			result[key] = prev_val.lerp(next_val, t)
		elif prev_val is float:
			result[key] = lerpf(prev_val, next_val, t)
		else:
			result[key] = next_val

	return result

## Public API
func is_night() -> bool:
	return current_time < 5.5 or current_time > 19.5

func is_dawn() -> bool:
	return current_time >= 5.5 and current_time <= 7.5

func is_dusk() -> bool:
	return current_time >= 17.5 and current_time <= 19.5

func get_time_string() -> String:
	var hours = int(current_time)
	var minutes = int((current_time - hours) * 60)
	return "%02d:%02d" % [hours, minutes]

func set_time(hour: float) -> void:
	current_time = fmod(hour, 24.0)
	if current_time < 0:
		current_time += 24.0
	update_time_of_day()

func get_day_progress() -> float:
	# Returns 0.0 at midnight, 0.5 at noon, 1.0 at next midnight
	return current_time / 24.0
