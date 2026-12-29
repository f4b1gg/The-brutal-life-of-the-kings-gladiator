shader_type spatial;
// Geister (Klingen, Schilde, Seelen): durchscheinend, der Rand leuchtet. Farbe und Deckkraft kommen pro
// Stück aus den Zusatzdaten des MultiMesh.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying vec4 tint;

void vertex() {
	tint = INSTANCE_CUSTOM;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.4);
	float shimmer = 0.9 + 0.1 * sin(TIME * 9.0 + UV.y * 7.0 + VERTEX.y * 5.0);
	ALBEDO = tint.rgb * (0.34 + 1.7 * rim) * shimmer;
	ALPHA = clamp(tint.a, 0.0, 1.0);
}
