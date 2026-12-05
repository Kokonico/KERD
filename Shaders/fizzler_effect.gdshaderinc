group_uniforms field;
uniform vec3 field_color : source_color = vec3(0.35, 0.7, 1.0);
uniform float intensity : hint_range(0.0, 2.0, 0.01) = 0.55;
uniform float flash : hint_range(0.0, 2.0, 0.01) = 0.0;

group_uniforms pattern;
uniform vec2 pattern_density = vec2(1.0, 1.0);
uniform float flow_speed : hint_range(0.0, 3.0, 0.01) = 1.0;
uniform float membrane_strength : hint_range(0.0, 1.0, 0.01) = 0.34;
uniform float filament_strength : hint_range(0.0, 2.0, 0.01) = 0.25;
uniform float rail_strength : hint_range(0.0, 3.0, 0.01) = 1.05;
uniform float rail_width : hint_range(0.005, 0.15, 0.001) = 0.032;
uniform float spark_strength : hint_range(0.0, 2.0, 0.01) = 0.75;
uniform float interference_strength : hint_range(0.0, 1.0, 0.01) = 0.25;

group_uniforms;
#ifdef FIZZLER_REFRACTION
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
group_uniforms refraction;
uniform float distortion_strength : hint_range(0.0, 40.0, 0.1) = 4.0;
uniform float dispersion : hint_range(0.0, 0.5, 0.01) = 0.16;
uniform float refraction_blend : hint_range(0.0, 1.0, 0.01) = 1.0;
uniform float field_haze : hint_range(0.0, 0.5, 0.01) = 0.065;

group_uniforms;
#endif

const float TAU_F = 6.28318530718;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), w.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), w.x), w.y);
}

float filament(float phase, float width, float footprint) {
	float d = abs(fract(phase + 0.5) - 0.5);
	float aa = max(footprint * 0.5, 0.001);
	float resolved = 1.0 - smoothstep(max(width - aa, 0.0), width + aa, d);
	return mix(resolved, 2.0 * width, smoothstep(0.16, 0.65, footprint));
}

float discharge(vec2 p, float t, vec2 footprint) {
	vec2 id = floor(p);
	vec2 f = fract(p);
	float seed = hash21(id + vec2(17.2, 4.8));
	float age = fract(t * 0.63 + seed);
	float envelope = smoothstep(0.05, 0.19, age) * (1.0 - smoothstep(0.42, 0.82, age));
	vec2 center = vec2(mix(0.24, 0.76, age), mix(0.23, 0.77, hash21(id + 8.3)));
	vec2 d = abs(f - center);
	float x = 1.0 - smoothstep(0.065, 0.20, d.x);
	float aa = clamp(footprint.y * 0.5, 0.005, 0.09);
	float y = 1.0 - smoothstep(0.025, 0.025 + aa, d.y);
	float lod = 1.0 - smoothstep(0.10, 0.48, max(footprint.x, footprint.y));
	return x * y * envelope * smoothstep(0.66, 0.90, seed) * lod;
}

#ifdef FIZZLER_REFRACTION
vec2 guarded_uv(vec2 origin, vec2 delta, vec2 depth_gradient, float depth_here,
		float depth_sign, vec2 margin) {
	vec2 target = clamp(origin + delta, margin, vec2(1.0) - margin);
	float plane_depth = depth_here + dot(depth_gradient, target - origin);
	float opaque_depth = textureLod(scene_depth, target, 0.0).r;
	float separation = (plane_depth - opaque_depth) * depth_sign;
	return mix(origin, target, smoothstep(-0.000001, 0.000015, separation));
}
#endif

void fragment() {
	vec2 uv = UV;
	vec2 density = max(pattern_density, vec2(0.05));
	vec2 p = uv * density;
	vec2 pixel = max(fwidth(p), vec2(0.00001));
	float t = TIME * flow_speed;

	float warp = noise2(p * vec2(3.0, 8.0) + vec2(-t * 0.41, t * 0.09));
	float drift = noise2(p * vec2(6.0, 12.0) + vec2(t * 0.32, -t * 0.12));
	float phase_a = p.y * 36.0 + p.x * 0.62 + (warp - 0.5) * 1.45 - t * 0.23;
	float phase_b = p.y * 61.0 - p.x * 1.17 + (drift - 0.5) * 1.10 + t * 0.36;
	float line_a = filament(phase_a, 0.070, fwidth(phase_a));
	float line_b = filament(phase_b, 0.037, fwidth(phase_b));
	float current = noise2(p * vec2(7.0, 19.0) - vec2(t * 1.35, t * 0.17));
	float current_lod = 1.0 - smoothstep(0.30, 0.90, max(pixel.x * 7.0, pixel.y * 19.0));
	current = mix(0.5, current, current_lod);
	float strands = line_a * mix(0.18, 1.0, current) + line_b * 0.43;

	float carrier = 0.5 + 0.5 * sin(TAU_F * (p.x * 2.8 - t * 0.67 + warp * 0.37));
	float counter = 0.5 + 0.5 * sin(TAU_F * (p.x * 5.1 + t * 0.41 - p.y * 0.72));
	float interference = carrier * carrier * (0.30 + 0.70 * counter);
	float band_lod = 1.0 - smoothstep(0.12, 0.48, max(pixel.x * 5.1, pixel.y * 0.72));
	interference = mix(0.24, interference, band_lod);

	float edge_distance = min(uv.x, 1.0 - uv.x);
	float width = max(rail_width, 0.001);
	float edge_aa = max(fwidth(uv.x) * 0.5, 0.0001);
	float rail = 1.0 - smoothstep(max(width * 0.13 - edge_aa, 0.0), width * 0.40 + edge_aa, edge_distance);
	float corona = exp(-max(edge_distance, 0.0) / width * 2.8);
	float rail_phase = p.y * 22.0 + t * 1.3;
	float rail_pulse = 0.65 + 0.35 * sin(TAU_F * rail_phase) * (1.0 - smoothstep(0.12, 0.5, pixel.y * 22.0));

	vec2 spark_p = p * vec2(9.0, 29.0);
	float spark = discharge(spark_p, t, pixel * vec2(9.0, 29.0));
	float base = membrane_strength * (0.14 + 0.34 * warp);
	float energy = base + strands * filament_strength * (0.40 + corona * 0.45);
	energy += interference * interference_strength * 0.32;
	energy += corona * rail_strength * (0.23 + 0.24 * rail_pulse);
	float core = rail * rail_strength * (0.56 + 0.34 * rail_pulse) + spark * spark_strength;

	float power = max(intensity, 0.0);
	float event = max(flash, 0.0);
	vec3 tint = max(field_color, vec3(0.0));
	vec3 ion = mix(tint, vec3(0.92, 0.97, 1.0), 0.47);
	vec3 radiance = (tint * energy + ion * core) * power;
	radiance += (tint * (0.34 + 0.45 * carrier) + ion * (rail * 0.46 + strands * 0.27)) * event;

#ifdef FIZZLER_REFRACTION
	float curl = noise2(p * vec2(4.2, 3.1) + vec2(t * 0.24, -t * 0.18));
	float ripple_x = sin(TAU_F * (p.y * 2.1 + warp * 0.55 - t * 0.55));
	float ripple_y = sin(TAU_F * (p.x * 2.4 + curl * 0.63 + t * 0.38));
	vec2 bend = vec2((warp - 0.5) * 1.55 + ripple_x * 0.25,
		(curl - 0.5) * 1.5 + ripple_y * 0.25);
	bend += vec2(sin(TAU_F * (p.x * 4.0 - p.y * 1.2 - t * 1.0)),
		cos(TAU_F * (p.y * 4.2 + p.x * 0.7 + t * 0.74))) * 0.12;
	vec2 edge_uv = min(uv, vec2(1.0) - uv);
	float boundary = smoothstep(0.0, 0.045, edge_uv.x) * smoothstep(0.0, 0.035, edge_uv.y);
	float grazing = smoothstep(0.035, 0.32, abs(dot(normalize(NORMAL), normalize(VIEW))));
	float resolved = 1.0 - smoothstep(0.10, 0.32, max(pixel.x, pixel.y));
	float activation = clamp(power / 0.55 + event * 0.7, 0.0, 2.0);
	vec2 texel = 1.0 / max(VIEWPORT_SIZE, vec2(1.0));
	vec2 delta = bend * distortion_strength * (VIEWPORT_SIZE.y / 720.0) * texel;
	delta *= boundary * grazing * resolved * activation * (1.0 + event * 0.65);
	vec2 room = min(SCREEN_UV, vec2(1.0) - SCREEN_UV) / texel;
	delta *= smoothstep(1.0, 22.0, min(room.x, room.y));

	vec2 sx = dFdx(SCREEN_UV);
	vec2 sy = dFdy(SCREEN_UV);
	float zx = dFdx(FRAGCOORD.z);
	float zy = dFdy(FRAGCOORD.z);
	float det = sx.x * sy.y - sx.y * sy.x;
	vec2 depth_gradient = vec2(0.0);
	if (abs(det) > 0.000000000001) {
		depth_gradient = vec2(zx * sy.y - zy * sx.y, sx.x * zy - sy.x * zx) / det;
	}
	float depth_sign = PROJECTION_MATRIX[2][2] >= 0.0 ? 1.0 : -1.0;
	vec2 margin = texel * 0.5;
	vec2 green_uv = guarded_uv(SCREEN_UV, delta, depth_gradient, FRAGCOORD.z, depth_sign, margin);
	vec3 refracted = textureLod(scene_color, green_uv, 0.0).rgb;
	if (dispersion > 0.001 && distortion_strength > 0.001) {
		vec2 red_uv = guarded_uv(SCREEN_UV, delta * (1.0 + dispersion), depth_gradient, FRAGCOORD.z, depth_sign, margin);
		vec2 blue_uv = guarded_uv(SCREEN_UV, delta * (1.0 - dispersion), depth_gradient, FRAGCOORD.z, depth_sign, margin);
		refracted.r = textureLod(scene_color, red_uv, 0.0).r;
		refracted.b = textureLod(scene_color, blue_uv, 0.0).b;
	}
	float haze = clamp(field_haze * (0.55 + warp * 0.9) * activation, 0.0, 0.65);
	vec3 transmitted = mix(refracted, refracted * tint + tint * 0.16, haze);
	float coverage = clamp(refraction_blend * activation, 0.0, 1.0);
	float opacity = max(coverage, clamp(max(max(radiance.r, radiance.g), radiance.b), 0.0, 1.0));
	vec3 original = textureLod(scene_color, SCREEN_UV, 0.0).rgb;
	ALBEDO = mix(original, transmitted, coverage / max(opacity, 0.0001)) + radiance / max(opacity, 0.0001);
	ALPHA = opacity;
#else
	ALBEDO = radiance;
	ALPHA = 1.0;
#endif
}
