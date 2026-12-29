shader_type spatial;
// Kuppel des Schilds (Aegis): vom Rand her sichtbar, mit Waben, von innen nur ein Hauch.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float power = 1.0;
uniform float pulse = 0.0;

float honeycomb(vec2 p) {
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(fract(p) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float cells = 1.0 - smoothstep(0.0, 0.12, honeycomb(UV * vec2(42.0, 21.0)));
	float ground = smoothstep(0.4, 0.5, UV.y);
	float a = 0.05 + 0.4 * rim + cells * (0.13 + 0.35 * pulse) + ground * 0.25;
	ALBEDO = tint.rgb * (1.0 + pulse);
	ALPHA = clamp(a * power, 0.0, 1.0);
}
