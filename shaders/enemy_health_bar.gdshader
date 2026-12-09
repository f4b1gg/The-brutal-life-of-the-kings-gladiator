// HP-Leiste über dem Kopf eines Gegners (erst sichtbar, wenn er einmal getroffen wurde).
// Ein flaches Rechteck, das sich immer zur Kamera dreht. Bis "constant_size_until" Meter
// bleibt es auf dem Bildschirm gleich groß, weiter weg wird es langsam kleiner.
// Rot = Leben, Weiß = gerade verursachter Schaden (schrumpft nach kurzer Zeit weg).
// killable = 1: Ein voll aufgeladener Kettenzug tötet den Gegner jetzt (kill_color statt Rot).
// Die Werte pro Gegner kommen über set_instance_shader_parameter() aus enemy_manager.gd.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled;

instance uniform float health = 1.0; // 0..1
instance uniform float ghost = 1.0;  // 0..1, immer >= health
instance uniform float killable = 0.0; // 0 oder 1

uniform vec4 back_color : source_color = vec4(0.08, 0.08, 0.08, 1.0);
uniform vec4 health_color : source_color = vec4(0.82, 0.19, 0.16, 1.0);
uniform vec4 ghost_color : source_color = vec4(1.0);
uniform vec4 kill_color : source_color = vec4(0.65, 1.0, 0.24, 1.0);
uniform float ref_distance = 5.0;        // in diesem Abstand hat die Leiste ihre Größe aus dem Mesh
uniform float constant_size_until = 12.0;
uniform float aspect = 8.0;              // Breite / Höhe, damit der Rand überall gleich dick ist
uniform float border = 0.18;             // Randdicke als Anteil der Höhe

void vertex() {
	float dist = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	VERTEX *= min(dist, constant_size_until) / ref_distance;
	// Zur Kamera drehen: Kamera-Achsen statt der eigenen Drehung verwenden.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float border_x = border / aspect;
	vec3 color = back_color.rgb;
	vec3 fill = mix(health_color.rgb, kill_color.rgb, killable);
	if (UV.x > border_x && UV.x < 1.0 - border_x && UV.y > border && UV.y < 1.0 - border) {
		float x = (UV.x - border_x) / (1.0 - 2.0 * border_x);
		if (x < health) {
			color = fill;
		} else if (x < ghost) {
			color = ghost_color.rgb;
		} else {
			color = mix(back_color.rgb, fill, 0.25);
		}
	}
	ALBEDO = color;
}
