shader_type spatial;
// Risse im Sand nach einem schweren Einschlag: dunkle Zacken, die von der Mitte nach außen laufen
// und nach einer Weile verblassen. INSTANCE_CUSTOM: x = Zufall, y = Zeitpunkt, z = Glut (0 bis 1).
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform float now = 0.0;
varying flat vec4 data;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void vertex() {
	data = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;
	float line = 0.0;
	for (int k = 0; k < 9; k++) {
		float fk = float(k) + data.x * 37.0;
		float at = (float(k) + 0.75 * hash(fk)) / 9.0;
		// Zickzack: Der Winkel springt mit dem Abstand.
		float bend = (hash(floor(r * 7.0) + fk * 3.1) - 0.5) * 0.045 + (hash(floor(r * 3.0) + fk) - 0.5) * 0.05;
		float d = abs(fract(a - at + bend + 0.5) - 0.5) * TAU * r;
		float reach = 0.55 + 0.45 * hash(fk * 1.7);
		float width = 0.045 * (1.0 - r / reach);
		line = max(line, (1.0 - smoothstep(width * 0.5, width, d)) * step(r, reach));
	}
	float age = now - data.y;
	float gone = 1.0 - smoothstep(5.0, 7.0, age);
	float grow = step(r, clamp(age * 9.0, 0.0, 1.0));
	float pit = (1.0 - smoothstep(0.0, 0.3, r)) * 0.45;
	float ember = data.z * (1.0 - smoothstep(0.0, 1.1, age));
	ALBEDO = vec3(0.05, 0.035, 0.025);
	EMISSION = vec3(1.0, 0.5, 0.12) * ember * line * 2.5;
	ROUGHNESS = 1.0;
	ALPHA = clamp(line * 0.85 + pit, 0.0, 0.9) * gone * grow;
}
