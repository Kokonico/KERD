shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float length = 2.5;
uniform vec4 color : source_color = vec4(0.35, 1.0, 0.42, 1.0);
uniform float energy = 3.0;

void vertex() {
	float along = 1.0 - UV.y;
	float sway = sin(along * 3.14159);
	VERTEX.x += sin(along * 9.0 - TIME * 7.0) * 0.12 * sway / max(length, 0.5);
	VERTEX.z += cos(along * 7.0 - TIME * 5.0) * 0.12 * sway / max(length, 0.5);
}

void fragment() {
	float along = 1.0 - UV.y;
	float bands = 0.5 + 0.5 * sin((along * length * 4.0 - TIME * 10.0) * 3.14159);
	float core = pow(abs(dot(NORMAL, VIEW)), 1.5);
	float ends = smoothstep(0.0, 0.06, along) * (1.0 - smoothstep(0.82, 1.0, along));
	ALBEDO = color.rgb * energy;
	ALPHA = clamp((0.3 + 0.7 * bands) * core * ends * intensity, 0.0, 1.0);
}
