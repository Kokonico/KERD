shader_type spatial;
render_mode cull_back;

uniform vec3 calm_color : source_color = vec3(0.35, 1.0, 0.45);
uniform vec3 angry_color : source_color = vec3(1.0, 0.25, 0.08);
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float energy = 3.0;
uniform float overload : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

varying float band_y;

void vertex() {
	band_y = VERTEX.y;
}

void fragment() {
	float speed = 0.6 + damage * 2.5;
	vec2 p = vec2(UV.x * 48.0, band_y * 0.3 - TIME * speed);
	float n = noise(p) * 0.6 + noise(p * 2.7 + 3.1) * 0.4;
	float bands = smoothstep(0.55, 0.9, n);
	float cracks = smoothstep(0.92 - damage * 0.25, 1.0, noise(vec2(UV.x * 110.0, band_y * 0.9)));
	vec3 color = mix(calm_color, angry_color, damage);
	float pulse = 0.8 + 0.2 * sin(TIME * (2.0 + damage * 10.0));
	color = mix(color, vec3(1.0, 0.93, 0.82), overload);
	pulse = mix(pulse, 0.6 + 0.4 * sin(TIME * 40.0), overload * 0.6);
	ALBEDO = color * 0.15;
	EMISSION = color * (0.3 + bands * 1.2 + cracks * 2.5 * damage) * energy * pulse * (1.0 + overload * 5.0);
	ROUGHNESS = 0.3;
}
