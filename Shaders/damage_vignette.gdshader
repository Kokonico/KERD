shader_type canvas_item;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(0.75, 0.02, 0.0, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= 1.25;
	float edge = smoothstep(0.55, 1.45, length(p));
	float vein = 0.85 + 0.15 * sin(atan(p.y, p.x) * 23.0 + length(p) * 9.0);
	COLOR = vec4(color.rgb * vein, clamp(edge * amount * 1.4, 0.0, 0.9));
}
