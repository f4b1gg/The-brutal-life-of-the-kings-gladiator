shader_type spatial;
// Arena-Sand ohne Textur: große Flecken, feine Körnung, geharkte Rillen, dunkler Rand an der Mauer.
render_mode diffuse_burley, specular_disabled;

uniform vec4 sand : source_color = vec4(0.79, 0.69, 0.54, 1.0);
uniform vec4 dark_sand : source_color = vec4(0.6, 0.48, 0.34, 1.0);
uniform vec2 half_size = vec2(30.0, 20.0);

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.27 + noise(p * 4.3 + 19.0) * 0.15 + noise(p * 9.1) * 0.08;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float near = clamp(1.0 - length(wp - CAMERA_POSITION_WORLD) / 22.0, 0.0, 1.0);
	float patches = fbm(p * 0.16);
	float medium = fbm(p * 0.9 + 31.0);
	float grain = noise(p * 38.0) * 0.6 + noise(p * 90.0) * 0.4;
	float ring = length(p / half_size);
	float rake = sin(ring * 95.0 + medium * 5.0) * 0.5 + 0.5;
	vec3 base = mix(dark_sand.rgb, sand.rgb, clamp(0.45 + patches * 0.55 + (medium - 0.5) * 0.45, 0.0, 1.0));
	base *= 1.0 - 0.07 * rake * smoothstep(0.35, 0.6, patches) ;
	base *= mix(1.0, 0.84 + 0.3 * grain, near);
	base = mix(base, dark_sand.rgb * 0.75, smoothstep(0.86, 1.02, ring + (medium - 0.5) * 0.12) * 0.75);
	ALBEDO = base;
	ROUGHNESS = 1.0;
	float bump = noise(p * 6.0) * 0.6 + noise(p * 17.0) * 0.4;
	float bx = noise((p + vec2(0.03, 0.0)) * 6.0) * 0.6 + noise((p + vec2(0.03, 0.0)) * 17.0) * 0.4;
	float bz = noise((p + vec2(0.0, 0.03)) * 6.0) * 0.6 + noise((p + vec2(0.0, 0.03)) * 17.0) * 0.4;
	vec3 n = normalize(vec3((bump - bx) * 2.2 * near, 1.0, (bump - bz) * 2.2 * near));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
