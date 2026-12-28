shader_type spatial;
// Druckwelle auf dem Boden (Konter, Parade, Himmelsfall): eine Lichtwand, die nach oben ausläuft,
// und dahinter ein heller Streifen am Boden. Das Mesh ist ein ganzer Kreis mit Radius 1,
// half_arc schneidet daraus den Bogen aus (Bogenmaß, 0 = Blickrichtung -z).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float half_arc = 1.0;
uniform float fade = 1.0;

varying float angle;

void vertex() {
	angle = (UV.x - 0.5) * TAU;
}

void fragment() {
	float edge = 1.0 - smoothstep(half_arc * 0.8, half_arc, abs(angle));
	float flames = 0.5 + 0.5 * sin(angle * 31.0 + TIME * 11.0) * sin(angle * 17.0 - TIME * 7.0);
	float a;
	if (UV2.x < 0.5) {
		// Wand: unten hell, oben zerfranst.
		float top = 0.45 + 0.55 * flames;
		a = (1.0 - smoothstep(0.0, top, UV.y)) * 0.9 + (1.0 - smoothstep(0.0, 0.12, UV.y)) * 0.8;
	} else {
		a = pow(UV.y, 3.0) * 0.75;
	}
	ALBEDO = tint.rgb * 1.7;
	ALPHA = clamp(a * edge * fade * tint.a, 0.0, 1.0);
}
