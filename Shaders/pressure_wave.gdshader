shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.55, 1.0);
uniform float energy = 4.0;

void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float glow = pow(rim, 3.0) + 0.06;
	ALBEDO = color.rgb * energy;
	ALPHA = clamp(glow * intensity, 0.0, 1.0);
}
