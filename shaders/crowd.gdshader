shader_type spatial;
// Publikum: ein MultiMesh, jeder Zuschauer hüpft und wirft die Arme hoch, je nach Stimmung (cheer 0..1).
// INSTANCE_CUSTOM: rgb = Farbe der Kleidung, a = Zufallswert.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform float cheer = 0.1;
uniform float glow = 0.0;

varying vec3 cloth;
varying float is_skin;

void vertex() {
	int part = int(UV.x + 0.5);
	float seed = INSTANCE_CUSTOM.a;
	float mood = smoothstep(seed * 0.85, seed * 0.85 + 0.25, cheer * 1.15);
	float beat = TIME * (6.0 + 3.0 * fract(seed * 7.3)) + seed * 60.0;
	if (part == 3 || part == 4) {
		float lift = mix(0.15, 2.5 + 0.35 * sin(beat * 1.3 + float(part)), mood);
		vec3 d = VERTEX - vec3(0.0, 0.62, 0.0);
		float s = sin(lift);
		float c = cos(lift);
		VERTEX = vec3(0.0, 0.62, 0.0) + vec3(d.x, c * d.y - s * d.z, s * d.y + c * d.z);
	}
	VERTEX.x += sin(TIME * 0.9 + seed * 30.0) * 0.03 * VERTEX.y;
	VERTEX.y += abs(sin(beat)) * 0.24 * mood;
	cloth = INSTANCE_CUSTOM.rgb;
	is_skin = part == 0 ? 0.0 : 1.0;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 base = pow(mix(cloth, COLOR.rgb, is_skin), vec3(2.2));
	ALBEDO = base;
	ROUGHNESS = 1.0;
	EMISSION = base * glow;
}
