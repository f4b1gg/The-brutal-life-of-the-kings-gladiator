shader_type spatial;
// Bewegt die Low-Poly-Figuren (scripts/enemies/figures.gd) ohne Skelett. Das Körperteil steht in UV.x
// (MeshKit.Part). Pro Figur kommen nur ein paar Zahlen vom EnemyManager, den Rest rechnet die Grafikkarte.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// x = Schrittphase, y = Schrittweite (0 steht, 1 läuft), z = Anheben der Arme (Bogenmaß), w = Zufallswert
instance uniform vec4 gait = vec4(0.0, 0.0, 0.0, 0.0);
// x = goldenes/rotes Aufblitzen, y = weißes Aufblitzen beim Treffer, z = Ellbogen, w = Handgelenk (Bogenmaß)
instance uniform vec4 look = vec4(0.0, 0.0, 0.0, 0.0);
instance uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform vec4 flash_color : source_color = vec4(1.0, 0.76, 0.1, 1.0);
uniform float flash_energy = 1.6;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.66, 1.0);
uniform float hip_height = 0.86;
uniform float knee_height = 0.46;
uniform float shoulder_height = 1.36;
uniform float elbow = 0.3;
uniform float wrist = 0.58;
uniform float glow_energy = 3.0;

varying float is_glow;
varying float is_weapon;

vec3 turn_x(vec3 p, vec3 pivot, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 d = p - pivot;
	return pivot + vec3(d.x, c * d.y - s * d.z, s * d.y + c * d.z);
}

void vertex() {
	int part = int(UV.x + 0.5);
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float amp = gait.y;
	float phase = gait.x;
	is_glow = part == 7 ? 1.0 : 0.0;
	is_weapon = 0.0;
	if (part == 1 || part == 2) {
		float p = phase + (part == 2 ? PI : 0.0);
		float knee = -max(0.0, sin(p + 1.1)) * 1.25 * amp;
		if (v.y < knee_height) {
			v = turn_x(v, vec3(0.0, knee_height, 0.0), knee);
			n = turn_x(n, vec3(0.0), knee);
		}
		float swing = sin(p) * 0.75 * amp;
		v = turn_x(v, vec3(0.0, hip_height, 0.0), -swing);
		n = turn_x(n, vec3(0.0), -swing);
	} else if (part == 3 || part == 4) {
		float p = phase + (part == 4 ? PI : 0.0);
		float swing = sin(p) * 0.6 * amp + gait.z;
		v = turn_x(v, vec3(0.0, shoulder_height, 0.0), swing);
		n = turn_x(n, vec3(0.0), swing);
	} else if (part == 5) {
		// Stoff (Umhang, Robe): weht nach unten hin stärker.
		float hang = clamp((shoulder_height + 0.1 - v.y), 0.0, 1.5);
		v.z += sin(TIME * 5.0 + v.y * 5.0 + v.x * 4.0 + gait.w * 20.0) * 0.03 * hang * (0.4 + amp * 1.6);
		v.x += sin(TIME * 3.1 + v.y * 3.0 + gait.w * 11.0) * 0.018 * hang;
		v.z += amp * hang * hang * 0.12;
	} else if (part == 6 || part == 8) {
		// Waffenarm entlang -z ab der Schulter: die Waffe (8) knickt am Handgelenk, beides am Ellbogen.
		if (part == 8) {
			v = turn_x(v, vec3(0.0, 0.0, -wrist), look.w);
			n = turn_x(n, vec3(0.0), look.w);
			is_weapon = 1.0;
		}
		if (part == 8 || VERTEX.z < -elbow) {
			v = turn_x(v, vec3(0.0, 0.0, -elbow), look.z);
			n = turn_x(n, vec3(0.0), look.z);
		}
	}
	if (part != 6 && part != 8) {
		// Auf und ab beim Laufen, ruhiges Atmen im Stand.
		v.y += abs(sin(phase)) * 0.05 * amp;
		if (part != 1 && part != 2) {
			v.y += sin(TIME * 2.4 + gait.w * 40.0) * 0.008 * (1.0 - amp);
		}
	}
	VERTEX = v;
	NORMAL = n;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	// Gegner unterscheiden sich leicht in der Farbe.
	base *= tint.rgb;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(base, vec3(1.0), look.y * 0.4);
	METALLIC = COLOR.a < 0.95 ? 0.55 : 0.0;
	ROUGHNESS = COLOR.a < 0.95 ? 0.42 : 0.85;
	SPECULAR = 0.35;
	float gold = look.x * mix(0.08 + rim * 1.5, 1.5, is_weapon);
	ALBEDO = mix(ALBEDO, flash_color.rgb, clamp(look.x * mix(0.4, 1.0, is_weapon), 0.0, 1.0));
	EMISSION = rim_color.rgb * rim * 0.12 + flash_color.rgb * gold * flash_energy + vec3(1.0, 0.85, 0.8) * look.y * (0.1 + rim * 0.9) + base * is_glow * glow_energy;
}
