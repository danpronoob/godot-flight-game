shader_type spatial;
render_mode cull_disabled;

// Height-based terrain coloring shader
// Optimized for Raspberry Pi 5 (GL Compatibility renderer)

// Height thresholds (as ratio of max_height)
uniform float water_threshold : hint_range(0.0, 1.0) = 0.02;
uniform float sand_threshold : hint_range(0.0, 1.0) = 0.05;
uniform float grass_threshold : hint_range(0.0, 1.0) = 0.5;
uniform float rock_threshold : hint_range(0.0, 1.0) = 0.75;

// Terrain colors
uniform vec3 water_color : source_color = vec3(0.2, 0.35, 0.5);
uniform vec3 sand_color : source_color = vec3(0.76, 0.7, 0.5);
uniform vec3 grass_color_low : source_color = vec3(0.2, 0.5, 0.15);
uniform vec3 grass_color_high : source_color = vec3(0.25, 0.4, 0.18);
uniform vec3 rock_color : source_color = vec3(0.45, 0.42, 0.38);
uniform vec3 snow_color : source_color = vec3(0.95, 0.97, 1.0);

// Terrain settings
uniform float max_height = 60.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;

// Pass height from vertex to fragment
varying float height_ratio;
varying vec3 world_position;

void vertex() {
	// Calculate height ratio for coloring
	height_ratio = clamp(VERTEX.y / max_height, 0.0, 1.0);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Simple hash for color variation
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Smooth interpolation helper
float smootherstep(float edge0, float edge1, float x) {
	float t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0);
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

void fragment() {
	// Add variation based on world position for natural look
	float variation = hash(floor(world_position.xz * 0.05)) * 0.08 - 0.04;
	float h = height_ratio + variation;

	// Slope-based variation (steeper = more rock)
	float slope = 1.0 - abs(dot(NORMAL, vec3(0.0, 1.0, 0.0)));

	vec3 color;

	if (h < water_threshold) {
		// Water/wetland areas
		color = water_color;
	} else if (h < sand_threshold) {
		// Beach/sand transition
		float t = smootherstep(water_threshold, sand_threshold, h);
		color = mix(water_color, sand_color, t);
	} else if (h < grass_threshold) {
		// Grass areas (majority of terrain)
		float t = smootherstep(sand_threshold, grass_threshold, h);
		vec3 grass = mix(grass_color_low, grass_color_high, t);
		// Add rock on steep slopes
		color = mix(grass, rock_color, slope * 0.5);
	} else if (h < rock_threshold) {
		// Rock/high grass transition
		float t = smootherstep(grass_threshold, rock_threshold, h);
		color = mix(grass_color_high, rock_color, t);
	} else {
		// Snow peaks
		float t = smootherstep(rock_threshold, 1.0, h);
		color = mix(rock_color, snow_color, t);
	}

	// Add subtle variation to break up solid colors
	float noise_variation = hash(world_position.xz * 0.2) * 0.06 - 0.03;
	color = clamp(color + vec3(noise_variation), vec3(0.0), vec3(1.0));

	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
}
