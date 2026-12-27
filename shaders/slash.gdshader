shader_type spatial;
// Schwertspur: ein Bogen vor der Kamera, der beim Schlag kurz aufleuchtet und vergeht.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform float progress = 1.0;
uniform vec4 tint : source_color = vec4(0.85, 0.92, 1.0, 1.0);

void fragment() {
	float head = progress * 1.7;
	float behind = head - UV.x;
	float trail = smoothstep(0.0, 0.05, behind) * (1.0 - smoothstep(0.1, 0.75, behind));
	float taper = sin(clamp(UV.x, 0.0, 1.0) * PI);
	float band = smoothstep(0.15, 0.95, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y));
	float streak = 0.75 + 0.25 * sin(UV.y * 60.0);
	float a = trail * band * taper * streak * 0.36;
	ALBEDO = tint.rgb;
	ALPHA = a;
}
