shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley;

// Cloud animation shader - optimized for Raspberry Pi 5
// Uses procedural noise instead of texture for portability

uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 0.85);
uniform float cloud_speed : hint_range(0.01, 0.2) = 0.03;
uniform float noise_scale : hint_range(1.0, 10.0) = 3.0;
uniform float edge_softness : hint_range(0.0, 2.0) = 1.2;
uniform float puffiness : hint_range(0.0, 1.0) = 0.5;
uniform float brightness : hint_range(0.5, 1.5) = 1.0;

// Simple hash function for procedural noise
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Value noise
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f); // Smoothstep

	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));

	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// FBM (Fractal Brownian Motion) for cloud-like noise
float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	float frequency = 1.0;

	for (int i = 0; i < 4; i++) {
		value += amplitude * noise(p * frequency);
		frequency *= 2.0;
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	// Subtle vertex displacement for billowing effect
	float displacement = fbm(UV * 2.0 + TIME * cloud_speed * 0.5) * puffiness * 0.1;
	VERTEX += NORMAL * displacement;
}

void fragment() {
	// Animated UV for churning clouds
	vec2 animated_uv = UV * noise_scale + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.7);

	// Multi-layer noise for cloud texture
	float cloud_noise = fbm(animated_uv);
	float detail_noise = fbm(animated_uv * 2.0 + 100.0);

	// Combine noise layers
	float combined = cloud_noise * 0.7 + detail_noise * 0.3;

	// Edge falloff - softer edges toward sphere boundary
	float dist_from_center = length(UV - 0.5) * 2.0;
	float edge_alpha = 1.0 - smoothstep(0.3, 1.0, dist_from_center * edge_softness);

	// Calculate final alpha with noise variation
	float alpha = smoothstep(0.3, 0.6, combined) * edge_alpha * cloud_color.a;

	// Slight color variation based on noise (lighter/darker patches)
	vec3 final_color = cloud_color.rgb * (0.9 + combined * 0.2) * brightness;

	ALBEDO = final_color;
	ALPHA = alpha;

	// Subtle emission for clouds to glow slightly
	EMISSION = final_color * 0.1;
}
