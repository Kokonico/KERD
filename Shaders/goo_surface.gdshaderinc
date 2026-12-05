group_uniforms color;
uniform vec3 deep_color : source_color = vec3(0.64, 0.79, 0.82);
uniform vec3 glow_color : source_color = vec3(0.91, 0.99, 1.0);
uniform float glow_strength : hint_range(0.0, 4.0, 0.01) = 0.15;
group_uniforms flow;
uniform float scale : hint_range(0.05, 5.0, 0.01) = 0.55;
uniform float speed : hint_range(0.0, 2.0, 0.01) = 0.25;

group_uniforms surface;
uniform float wave_height : hint_range(0.0, 0.20, 0.001) = 0.025;
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 1.15;
uniform float foam_strength : hint_range(0.0, 2.0, 0.01) = 0.40;
uniform float bubble_strength : hint_range(0.0, 2.0, 0.01) = 0.38;
uniform float surface_roughness : hint_range(0.08, 0.9, 0.01) = 0.19;
uniform float sediment_strength : hint_range(0.0, 1.0, 0.01) = 0.25;

group_uniforms flow;
uniform vec2 flow_direction = vec2(0.85, 0.35);
group_uniforms surface;
uniform float ribbon_strength : hint_range(0.0, 1.0, 0.01) = 0.46;
uniform float pearl_strength : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform float wet_coat : hint_range(0.0, 1.0, 0.01) = 0.7;
group_uniforms cleanse;
uniform float cleanse_pulse : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec2 cleanse_origin = vec2(0.0);
uniform float cleanse_radius : hint_range(0.0, 20.0, 0.01) = 0.0;
uniform float cleanse_width : hint_range(0.05, 2.0, 0.01) = 0.3;
group_uniforms;

#ifdef GOO_NOISE_LOOKUP
// RGBA stores the four corners of a repeating 128-cell noise lattice.
uniform sampler2D noise_cells : repeat_enable, filter_nearest;
#endif

varying vec2 pool_xz;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 noise_grad(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f - 1.0) * (f - 1.0);
#ifdef GOO_NOISE_LOOKUP
	vec4 corners = textureLod(noise_cells, (i + 0.5) / 128.0, 0.0);
	float a = corners.r;
	float b = corners.g;
	float c = corners.b;
	float d = corners.a;
#else
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
#endif
	float k = a - b - c + d;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
		du.x * (b - a + k * u.y), du.y * (c - a + k * u.x));
}

vec3 wave(vec2 p, float t) {
	vec2 k1 = vec2(0.76, 0.27);
	vec2 k2 = vec2(-0.39, 1.12);
	vec2 k3 = vec2(1.62, -0.86);
	float a = dot(p, k1) + t * 2.1;
	float b = dot(p, k2) - t * 1.6;
	float c = dot(p, k3) + t * 2.7;
	float height = sin(a) * 0.57 + sin(b) * 0.30 + sin(c) * 0.13;
	vec2 slope = cos(a) * k1 * 0.57 + cos(b) * k2 * 0.30 + cos(c) * k3 * 0.13;
	return vec3(height, slope) * wave_height;
}

float detail_weight(float footprint) {
	return 1.0 - smoothstep(0.18, 0.75, footprint);
}

vec3 bubbles(vec2 p, float t, float footprint) {
	float detail = detail_weight(footprint);
	if (detail <= 0.0) {
		return vec3(0.0);
	}
	vec2 id = floor(p);
	vec2 f = fract(p);
	float seed = hash21(id + vec2(29.0, 17.0));
	vec2 center = vec2(hash21(id + 3.7), hash21(id + 15.9));
	center = mix(vec2(0.37), vec2(0.63), center);
	float age = fract(t * mix(0.18, 0.34, seed) + hash21(id + 42.0));
	float radius = mix(0.032, 0.135, smoothstep(0.0, 0.61, age));
	vec2 offset = f - center;
	float d = length(offset);
	float aa = clamp(footprint * 0.5, 0.001, 0.035);
	float life = smoothstep(0.02, 0.15, age) * (1.0 - smoothstep(0.56, 0.67, age));
	float ring = 1.0 - smoothstep(0.008, 0.016 + aa, abs(d - radius));
	float cap = 1.0 - smoothstep(max(radius - aa, 0.0), radius + aa, d);
	float ripple_radius = mix(0.135, 0.27, smoothstep(0.60, 0.98, age));
	float ripple = (1.0 - smoothstep(0.005, 0.012 + aa, abs(d - ripple_radius)))
		* smoothstep(0.60, 0.70, age) * (1.0 - smoothstep(0.75, 0.98, age));
	float highlight = clamp(0.55 + dot(offset / max(d, 0.001), vec2(-0.45, 0.35)), 0.0, 1.0);
	float mask = smoothstep(0.46, 0.72, seed) * detail;
	return vec3(cap * life, ring * life * highlight, ripple) * mask;
}

void vertex() {
	pool_xz = VERTEX.xz;
	VERTEX.y += wave(pool_xz, TIME * speed).x;
}

void fragment() {
	float t = TIME * speed;
	float s = max(scale, 0.001);
	vec2 p = pool_xz * s;
	vec2 flow = flow_direction / max(length(flow_direction), 0.001);

	vec2 axis = length(flow_direction) > 0.001 ? flow : vec2(1.0, 0.0);
	vec2 across = vec2(-axis.y, axis.x);
	vec2 advected = p - flow * t * 0.24;
	vec2 stream = vec2(dot(advected, axis), dot(advected, across));
	vec2 pixel = fwidth(p);
	float footprint = max(pixel.x, pixel.y);

	vec3 n0 = noise_grad(stream * vec2(0.56, 1.25) + vec2(0.0, t * 0.07));
	vec3 n1 = noise_grad(stream * vec2(0.92, 1.72) + vec2(19.3, 7.1));
	vec2 warp = vec2(n0.x, n1.x) - 0.5;
	vec2 q = stream * vec2(0.80, 2.75) + warp * 1.75;
	float folded = noise_grad(q).x;
	float grain_detail = detail_weight(footprint * 12.0);
	float grain = 0.5;
	if (grain_detail > 0.0) {
		grain = mix(0.5, noise_grad(stream * vec2(4.5, 9.0) + warp * 1.6).x, grain_detail);
	}
	float body = mix(n0.x, folded, 0.68);
	body = mix(0.5, body, detail_weight(footprint * 4.0));
	float ribbon = smoothstep(0.24, 0.80, body);
	float contour = abs(folded - 0.61);
	float aa = clamp(fwidth(folded) * 0.60, 0.004, 0.12);
	float foam = (1.0 - smoothstep(0.012, 0.045 + aa, contour))
		* smoothstep(0.44, 0.74, n1.x * 0.65 + grain * 0.35)
		* detail_weight(footprint * 5.5) * max(foam_strength, 0.0);

	vec3 gas = bubbles(advected * 3.2 + vec2(8.2, 3.4), t, footprint * 3.2)
		* max(bubble_strength, 0.0);
	vec2 cleanse_slope = vec2(0.0);
	float pulse = 0.0;
	if (cleanse_pulse > 0.0) {
		vec2 from_origin = pool_xz - cleanse_origin;
		float radial_distance = length(from_origin);
		float band = radial_distance - max(cleanse_radius, 0.0);
		float width = max(cleanse_width, 0.05) + max(fwidth(radial_distance), 0.001);
		float pulse_coordinate = band / width;
		pulse = exp(-pulse_coordinate * pulse_coordinate) * clamp(cleanse_pulse, 0.0, 1.0);
		float pulse_slope = -2.0 * band / max(width * width, 0.0025) * pulse;
		cleanse_slope = from_origin / max(radial_distance, 0.001) * pulse_slope * 0.014;
	}

	vec2 micro_slope = vec2(0.0);
	float small_detail = detail_weight(footprint * 3.4);
	if (small_detail > 0.0) {
		vec3 small = noise_grad(advected * 3.4 + vec2(-t * 0.16, t * 0.13));
		micro_slope = small.yz * (s * 3.4 * 0.022) * small_detail;
	}
	float tiny_detail = detail_weight(footprint * 10.5);
	if (tiny_detail > 0.0) {
		vec3 tiny = noise_grad(advected * 10.5 + vec2(t * 0.12, t * 0.08));
		micro_slope += tiny.yz * (s * 10.5 * 0.0045) * tiny_detail;
	}
	vec2 slope = wave(pool_xz, t).yz + micro_slope * max(normal_strength, 0.0) + cleanse_slope;
	vec3 normal_world = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 normal_view = normalize(mat3(VIEW_MATRIX) * normal_world);
	NORMAL = normal_view * (dot(NORMAL, normal_view) < 0.0 ? -1.0 : 1.0);

	vec3 base = max(deep_color, vec3(0.0));
	vec3 pearl = max(glow_color, vec3(0.0));
	float folds = (ribbon - 0.5) * clamp(ribbon_strength, 0.0, 1.0);
	float fine = (grain - 0.5) * clamp(sediment_strength, 0.0, 1.0) * 0.12;
	vec3 color = base * (0.92 + folds * 0.38 + fine);
	color = mix(color, pearl, clamp(0.13 + folds * 0.32, 0.0, 0.5));
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 4.0);
	color = mix(color, pearl, fresnel * clamp(pearl_strength, 0.0, 1.0) * 0.32);
	color = mix(color, pearl, clamp(foam * 0.62 + gas.y * 0.45, 0.0, 0.8));
	color *= 1.0 - clamp(gas.x * 0.075, 0.0, 0.16);
	color = mix(color, pearl, pulse * 0.35);
	ALBEDO = color;
	EMISSION = pearl * (0.65 + ribbon * 0.25 + foam * 0.4
    + gas.y * 0.3 + pulse * 1.5) * glow_strength;
	ROUGHNESS = clamp(surface_roughness + (1.0 - ribbon) * 0.05
		+ (grain - 0.5) * 0.035 + foam * 0.19 + gas.x * 0.05 - pulse * 0.035, 0.08, 0.95);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	CLEARCOAT = clamp(wet_coat, 0.0, 1.0) * (1.0 - clamp(foam * 0.45, 0.0, 0.8));
	CLEARCOAT_ROUGHNESS = clamp(surface_roughness * 0.62, 0.07, 0.65);
}
