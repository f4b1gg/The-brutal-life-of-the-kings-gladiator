shader_type particles;
// Bewegung aller Kampf-Teilchen (Blut, Funken, Staub). Eigener Shader, weil Godots Standard-Material die
// Farbe überschreibt, die emit_particle() mitgibt. CUSTOM: x = Drehung, y = Alter 0..1, z = Größe, w = Deckkraft.

uniform float gravity = -12.0;
uniform float drag = 0.0;
uniform float size_start = 1.0;
uniform float size_end = 0.0;
uniform float fade = 0.0; // 1 = wird durchsichtig
uniform bool sticks = false; // bleibt am Boden liegen

void start() {
	CUSTOM = vec4(fract(sin(float(NUMBER) * 12.9898) * 43758.5453) * 6.283, 0.0, length(TRANSFORM[0].xyz), COLOR.a);
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	if (CUSTOM.y >= 1.0) {
		ACTIVE = false;
	}
	VELOCITY.y += gravity * DELTA;
	VELOCITY *= max(0.0, 1.0 - drag * DELTA);
	if (sticks && TRANSFORM[3].y < 0.02 && VELOCITY.y < 0.0) {
		VELOCITY = vec3(0.0, -0.0001, 0.0);
	}
	float size = max(0.001, CUSTOM.z * mix(size_start, size_end, CUSTOM.y * CUSTOM.y));
	TRANSFORM[0].xyz = vec3(size, 0.0, 0.0);
	TRANSFORM[1].xyz = vec3(0.0, size, 0.0);
	TRANSFORM[2].xyz = vec3(0.0, 0.0, size);
	COLOR.a = CUSTOM.w * mix(1.0, 1.0 - CUSTOM.y, fade);
}
