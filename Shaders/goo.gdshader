shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;

group_uniforms liquid;
uniform vec3 deep_color : source_color = vec3(0.32, 0.57, 0.64);
uniform vec3 glow_color : source_color = vec3(0.47, 0.88, 1.0);
uniform float glow_strength : hint_range(0.0, 8.0, 0.05) = 2.6;
uniform float surface_roughness : hint_range(0.035, 0.8, 0.005) = 0.13;
uniform float wet_coat : hint_range(0.0, 1.0, 0.01) = 0.7;
uniform float pearl_strength : hint_range(0.0, 1.0, 0.01) = 0.4;
uniform float sediment_strength : hint_range(0.0, 1.0, 0.01) = 0.25;

group_uniforms motion;
uniform float scale : hint_range(0.05, 5.0, 0.01) = 0.65;
uniform float speed : hint_range(0.0, 2.0, 0.01) = 0.38;
uniform vec2 flow_direction = vec2(0.85, 0.35);
uniform float wave_height : hint_range(0.0, 0.35, 0.005) = 0.11;
uniform float ribbon_strength : hint_range(0.0, 1.0, 0.01) = 0.7;
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 1.0;

group_uniforms foam;
uniform vec3 foam_color : source_color = vec3(0.92, 0.98, 1.0);
uniform float foam_coverage : hint_range(0.0, 1.0, 0.01) = 0.15;
uniform float foam_strength : hint_range(0.0, 2.0, 0.01) = 1.45;
uniform float bubble_strength : hint_range(0.0, 2.0, 0.01) = 0.65;
uniform float bubble_density : hint_range(0.25, 3.0, 0.01) = 1.0;

group_uniforms cleansing;
uniform float cleanse_pulse : hint_range(0.0, 1.0, 0.01) = 0.0;
uniform vec2 cleanse_origin = vec2(0.0);
uniform float cleanse_radius : hint_range(0.0, 20.0, 0.01) = 0.0;
uniform float cleanse_width : hint_range(0.05, 2.0, 0.01) = 0.3;
group_uniforms;

varying vec2 pool_xz;
varying vec2 wave_slope;
varying float wave_level;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float k = a - b - c + d;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
		du * vec2(b - a + k * u.y, c - a + k * u.x));
}

vec2 direction_axis() {
	float l = length(flow_direction);
	return l > 0.0001 ? flow_direction / l : vec2(1.0, 0.0);
}

void vertex() {
	pool_xz = VERTEX.xz;
	vec2 axis = direction_axis();
	vec2 side = vec2(-axis.y, axis.x);
	vec2 k0 = axis * 2.1 + side * 0.45;
	vec2 k1 = axis * 0.68 - side * 2.7;
	vec2 k2 = axis * 3.8 + side * 1.6;
	float t = TIME * speed;
	float a = dot(pool_xz, k0) - t * 1.65;
	float b = dot(pool_xz, k1) - t * 1.07;
	float c = dot(pool_xz, k2) + t * 0.8;
	float sa = sin(a);
	float ca = cos(a);
	wave_level = 0.48 * sa + 0.26 * sin(b) + 0.13 * sin(c) + 0.13 * (2.0 * sa * ca);
	wave_slope = wave_height * (k0 * (0.48 * ca + 0.26 * (ca * ca - sa * sa))
		+ k1 * 0.26 * cos(b) + k2 * 0.13 * cos(c));
	VERTEX.y += wave_height * wave_level;
	vec3 up = normalize(vec3(-wave_slope.x, 1.0, -wave_slope.y));
	NORMAL = NORMAL.y < 0.0 ? -up : up;
}

void fragment() {
	vec2 axis = direction_axis();
	vec2 side = vec2(-axis.y, axis.x);
	float s = max(scale, 0.05);
	float t = TIME * speed;
	vec2 p = s * vec2(dot(pool_xz, axis), dot(pool_xz, side));
	p.x -= t * 0.44 * min(length(flow_direction), 2.0);

	vec3 bulk = field(p * vec2(0.83, 1.16) + vec2(2.7, t * 0.055));
	vec2 fold = p * vec2(1.45, 3.4);
	fold += (bulk.x - 0.5) * vec2(1.4, 3.3);
	fold.y += 0.22 * wave_level;
	vec3 ribbon = field(fold + vec2(9.6, 17.3));

	vec2 fine_scale = vec2(8.0, 12.0) * max(bubble_density, 0.25);
	vec2 fine_uv = p * fine_scale + (bulk.x - 0.5) * vec2(2.5, 4.0) + vec2(3.2, 8.1);
	vec2 fp = fwidth(fine_uv);
	float detail = 1.0 - smoothstep(0.22, 0.85, max(fp.x, fp.y));
	vec3 grain = field(fine_uv);
	float froth = (grain.x - 0.5) * detail * clamp(bubble_strength, 0.0, 2.0);

	float distribution = clamp(0.52 * bulk.x + 0.48 * ribbon.x + 0.045 * wave_level + 0.10 * froth, 0.0, 1.0);
	float threshold = mix(1.14, -0.14, clamp(foam_coverage, 0.0, 1.0));
	float edge = clamp(fwidth(distribution) * 0.8, 0.035, 0.14);
	float coverage = smoothstep(threshold - edge, threshold + edge, distribution);
	float strength = clamp(foam_strength, 0.0, 2.0);
	float foam = coverage * (1.25 * strength / (0.5 + strength));
	foam = clamp(foam, 0.0, 1.0);

	vec2 db = bulk.yz * vec2(0.83, 1.16);
	vec2 dr = ribbon.yz * vec2(1.45, 3.4) + db * dot(ribbon.yz, vec2(1.4, 3.3));
	vec2 dg = grain.yz * fine_scale + db * dot(grain.yz, vec2(2.5, 4.0));
	float ribbon_filter = 1.0 - smoothstep(0.35, 1.15, max(fwidth(fold.x), fwidth(fold.y)));
	vec2 slope = (db * 0.055 + dr * 0.035 * ribbon_filter * ribbon_strength
		+ dg * 0.005 * detail * mix(0.6, 1.1, foam) * clamp(bubble_strength, 0.0, 2.0)) * s * normal_strength;
	vec2 world_slope = wave_slope + axis * slope.x + side * slope.y;

	float pulse = 0.0;
	if (cleanse_pulse > 0.001) {
		float dist = length(pool_xz - cleanse_origin);
		float width = max(cleanse_width, 0.05);
		pulse = (1.0 - smoothstep(0.0, width, abs(dist - max(cleanse_radius, 0.0)))) * cleanse_pulse;
	}

	vec3 nv = normalize(mat3(VIEW_MATRIX) * vec3(-world_slope.x, 1.0, -world_slope.y));
	NORMAL = dot(NORMAL, nv) < 0.0 ? -nv : nv;
	float fresnel = 1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0);
	fresnel *= fresnel;
	fresnel *= fresnel;

	float folds = (ribbon.x - 0.5) * ribbon_strength * ribbon_filter;
	vec3 liquid = deep_color * (0.78 + 0.60 * bulk.x + 0.37 * folds + froth * sediment_strength * 0.13);
	liquid = mix(liquid, foam_color, fresnel * pearl_strength * 0.32);
	vec3 cream = foam_color * (0.80 + 0.15 * bulk.x + 0.16 * froth);
	ALBEDO = clamp(mix(liquid, cream, foam), vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(surface_roughness, 0.48 + 0.09 * (1.0 - grain.x) * detail, foam);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	CLEARCOAT = wet_coat * (1.0 - 0.86 * foam);
	CLEARCOAT_ROUGHNESS = clamp(surface_roughness * 0.65, 0.04, 0.7);

	float light_amount = 0.10 + 0.16 * bulk.x + foam * (0.65 + 0.18 * froth) + pulse * 0.9;
	EMISSION = glow_color * max(glow_strength, 0.0) * max(light_amount, 0.0);
}
