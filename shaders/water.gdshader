shader_type spatial;

uniform vec4 water_color : source_color = vec4(0.2, 0.5, 0.8, 0.85);
uniform float wave_speed : hint_range(0.1, 5.0) = 1.0;
uniform float wave_height : hint_range(0.01, 2.0) = 0.3;
uniform float wave_frequency : hint_range(0.1, 10.0) = 2.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.1;

void vertex() {
	// Create wave effect using sine waves
	float wave1 = sin(VERTEX.x * wave_frequency + TIME * wave_speed) * wave_height;
	float wave2 = sin(VERTEX.z * wave_frequency * 0.8 + TIME * wave_speed * 1.2) * wave_height * 0.5;
	float wave3 = sin((VERTEX.x + VERTEX.z) * wave_frequency * 0.5 + TIME * wave_speed * 0.8) * wave_height * 0.3;

	VERTEX.y += wave1 + wave2 + wave3;

	// Calculate normals for proper lighting on waves
	float dx = cos(VERTEX.x * wave_frequency + TIME * wave_speed) * wave_height * wave_frequency;
	float dz = cos(VERTEX.z * wave_frequency * 0.8 + TIME * wave_speed * 1.2) * wave_height * 0.5 * wave_frequency * 0.8;

	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	ALBEDO = water_color.rgb;
	ALPHA = water_color.a;
	METALLIC = metallic;
	ROUGHNESS = roughness;

	// Add some specular highlights
	SPECULAR = 0.8;
}
