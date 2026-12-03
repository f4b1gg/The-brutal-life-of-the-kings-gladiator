// Roter Bildrand im Rage (scripts/ui/rage_vignette.gd setzt "strength" jedes Bild).
// Die Mitte bleibt frei, zum Rand hin wird es immer röter. strength 0 = unsichtbar.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.77, 0.08, 0.04, 1.0);
uniform float strength = 0.0;
uniform float inner = 0.45; // bis zu diesem Abstand von der Mitte ist nichts zu sehen
uniform float outer = 0.95; // hier ist der Rand voll eingefärbt

void fragment() {
	// Abstand von der Bildmitte, so gestreckt, dass die Ecken bei ca. 1 liegen.
	vec2 centered = (UV - 0.5) * 2.0;
	float distance_from_center = length(centered) * 0.7071;
	float edge = smoothstep(inner, outer, distance_from_center);
	COLOR = vec4(tint.rgb, tint.a * edge * clamp(strength, 0.0, 1.0));
}
