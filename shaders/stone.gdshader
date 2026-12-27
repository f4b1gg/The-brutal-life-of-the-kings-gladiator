shader_type spatial;
// Mauerwerk ohne Textur: Steinblöcke mit Fugen, jeder Block etwas anders gefärbt, unten staubig.
// mode 0 = Ring um die Arena (Mauer, Ränge), 1 = Quader (Türme, Rahmen), 2 = Säule.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(0.62, 0.58, 0.52, 1.0);
uniform vec4 dust : source_color = vec4(0.76, 0.66, 0.5, 1.0);
uniform vec2 block = vec2(1.25, 0.55);
uniform int mode = 0;
uniform float pillar_radius = 0.8;
uniform float joint = 0.05;

varying vec3 wp;
varying vec3 wn;
varying vec3 local_normal;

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
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_normal = NORMAL;
}

void fragment() {
	vec2 uv;
	bool flat_top = abs(wn.y) > 0.6;
	if (mode == 0) {
		uv.x = atan(wp.z * 1.5, wp.x) * 26.0;
		uv.y = flat_top ? length(vec2(wp.x, wp.z)) : wp.y;
	} else if (mode == 2) {
		uv = vec2(atan(local_normal.z, local_normal.x) * pillar_radius, wp.y);
	} else {
		uv = flat_top ? wp.xz : vec2(abs(wn.x) > abs(wn.z) ? wp.z : wp.x, wp.y);
	}
	vec2 cell = uv / block;
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	vec2 edge = min(f, 1.0 - f) * block;
	float away = clamp(1.0 - length(wp - CAMERA_POSITION_WORLD) / 70.0, 0.0, 1.0);
	float line = smoothstep(0.0, joint, min(edge.x, edge.y));
	float tint = 0.82 + 0.3 * hash(id) + 0.18 * (noise(uv * 3.0) - 0.5) + 0.1 * (noise(uv * 11.0) - 0.5);
	vec3 base = albedo.rgb * pow(COLOR.rgb, vec3(2.2)) * tint;
	base *= mix(1.0, mix(0.5, 1.0, line), away);
	// Regenspuren von oben, Staub am Fuß.
	base *= 1.0 - 0.22 * smoothstep(0.55, 0.9, noise(vec2(uv.x * 1.7, uv.y * 0.18)));
	base = mix(base, dust.rgb * 0.75, (1.0 - smoothstep(0.0, 1.1, wp.y + noise(uv * 1.5) * 0.7)) * 0.55);
	ALBEDO = base;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
