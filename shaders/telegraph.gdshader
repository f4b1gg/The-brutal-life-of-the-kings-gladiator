shader_type spatial;
// Warnfläche am Boden für die Angriffe des Riesen: Rand sofort sichtbar, innen läuft die Füllung bis zum
// Einschlag voll. Rot = ausweichen, Gold = parierbar.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

instance uniform float progress = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.13, 0.06, 1.0);
instance uniform float half_angle = 3.2; // Bogenmaß, ab PI ein voller Kreis (Mitte zeigt nach -z)

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = abs(atan(p.x, -p.y));
	float inside = step(r, 1.0) * step(angle, half_angle);
	float rim = smoothstep(0.9, 0.95, r) * step(r, 1.0);
	float sides = half_angle < 3.14 ? smoothstep(0.05, 0.0, (half_angle - angle) * r) : 0.0;
	float fill = step(r, progress) * (0.3 + 0.25 * smoothstep(progress - 0.25, progress, r));
	float pulse = 0.85 + 0.15 * sin(TIME * 18.0);
	ALBEDO = tint.rgb * 1.25;
	ALPHA = inside * clamp(max(max(rim, sides) * 0.95, 0.1 + fill), 0.0, 1.0) * pulse;
}
