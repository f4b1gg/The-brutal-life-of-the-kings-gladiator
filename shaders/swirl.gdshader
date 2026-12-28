shader_type spatial;
// Sog am Boden unter dem Tornado: Spiralarme laufen nach innen und zeigen, wie weit er zieht.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.95, 0.84, 0.62, 1.0);
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float arms = 0.5 + 0.5 * sin(a * 5.0 + log(max(r, 0.02)) * 9.0 + TIME * 13.0);
	arms = smoothstep(0.55, 1.0, arms);
	float rim = smoothstep(0.93, 0.98, r) * step(r, 1.0);
	float inside = 1.0 - smoothstep(0.9, 1.0, r);
	ALBEDO = tint.rgb;
	ALPHA = clamp((arms * 0.5 * inside * smoothstep(0.05, 0.3, r) + rim * 0.55) * fade, 0.0, 1.0);
}
