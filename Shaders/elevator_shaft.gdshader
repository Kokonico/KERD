shader_type spatial;
render_mode unshaded;

uniform float scroll = 0.0;
uniform vec3 light_color : source_color = vec3(1.0, 0.85, 0.6);

void fragment() {
	float y = fract(UV.y * 1.5 + scroll);
	float lamp = smoothstep(0.08, 0.0, abs(y - 0.5));
	float rib = step(0.9, fract(UV.y * 9.0 + scroll * 6.0)) * 0.08;
	ALBEDO = vec3(0.015) + light_color * lamp * 2.5 + vec3(rib);
}
