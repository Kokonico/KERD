shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.62, 0.3, 1.0);
uniform float energy = 3.0;
uniform float thickness : hint_range(0.01, 0.5) = 0.12;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float rag = hash(vec2(floor(angle * 24.0), 3.1)) * 0.06;
	float band = smoothstep(1.0 - thickness - rag, 1.0 - thickness * 0.35, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float fade = 1.0 - smoothstep(0.25, 1.0, progress);
	ALBEDO = color.rgb * energy;
	ALPHA = clamp(band * fade, 0.0, 1.0);
}
