shader_type spatial;

// Grass ground shader - creates a grass-like appearance with procedural variation
uniform vec3 grass_color_1 : source_color = vec3(0.15, 0.5, 0.1);
uniform vec3 grass_color_2 : source_color = vec3(0.2, 0.6, 0.15);
uniform vec3 grass_color_3 : source_color = vec3(0.1, 0.4, 0.08);
uniform float noise_scale : hint_range(0.001, 0.1) = 0.02;
uniform float detail_scale : hint_range(0.01, 1.0) = 0.1;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;

// Simple noise function
float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);

    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));

    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Fractal noise for more detail
float fbm(vec2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    for (int i = 0; i < 4; i++) {
        value += amplitude * noise(p);
        p *= 2.0;
        amplitude *= 0.5;
    }
    return value;
}

void fragment() {
    // World position for seamless tiling
    vec2 world_pos = UV * 2000.0; // Scale based on ground size

    // Large scale variation
    float large_noise = fbm(world_pos * noise_scale);

    // Small scale detail
    float detail_noise = fbm(world_pos * detail_scale);

    // Mix grass colors based on noise
    vec3 color = grass_color_1;
    color = mix(color, grass_color_2, large_noise);
    color = mix(color, grass_color_3, detail_noise * 0.3);

    // Add subtle brightness variation for grass blade effect
    float blade_effect = noise(world_pos * 0.5) * 0.15;
    color += vec3(blade_effect * 0.5, blade_effect, blade_effect * 0.3);

    ALBEDO = color;
    ROUGHNESS = roughness;
    METALLIC = 0.0;
}
