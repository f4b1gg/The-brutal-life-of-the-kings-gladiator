shader_type spatial;
// Blutfleck im Sand (MultiMesh, combat_fx.gd). INSTANCE_CUSTOM: x = Zufall, y = Entstehungszeit, z = Stärke.
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_disabled, diffuse_burley;

uniform vec4 blood : source_color = vec4(0.27, 0.035, 0.03, 1.0);
uniform float now = 0.0;
uniform float life = 45.0;

varying vec3 info;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	info = INSTANCE_CUSTOM.xyz;
}

void fragment() {
	float age = now - info.y;
	float grow = smoothstep(0.0, 0.9, age) * 0.35 + 0.65;
	vec2 p = (UV - 0.5) * 2.0;
	float angle = atan(p.y, p.x);
	float edge = 0.55 + 0.28 * noise(vec2(cos(angle), sin(angle)) * 2.2 + info.x * 91.0) + 0.16 * noise(vec2(cos(angle), sin(angle)) * 6.0 + info.x * 37.0);
	float shape = 1.0 - smoothstep(edge * 0.82, edge, length(p) / grow);
	float drops = step(0.83, noise(p * 9.0 + info.x * 53.0)) * (1.0 - smoothstep(0.7, 1.0, length(p)));
	float alpha = max(shape, drops * 0.8) * info.z * (1.0 - smoothstep(life * 0.7, life, age));
	ALBEDO = blood.rgb * mix(1.15, 0.7, smoothstep(0.0, 12.0, age)) * (0.75 + 0.4 * noise(p * 6.0 + info.x * 11.0));
	ROUGHNESS = mix(0.55, 1.0, smoothstep(0.0, 8.0, age));
	ALPHA = alpha * 0.88;
}
