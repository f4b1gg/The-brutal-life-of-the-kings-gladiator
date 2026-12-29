shader_type spatial;
// Trichter des Tornados: Staubstreifen laufen in Spiralen nach oben. UV.x = rundherum, UV.y = 0 unten, 1 oben.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.5, 0.34, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.92, 0.76, 1.0); // helle Streifen
uniform float fade = 1.0;
uniform float speed = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	// x läuft rundherum (Periode 12), damit keine Naht entsteht.
	float a = hash(vec2(mod(i.x, 12.0), i.y));
	float b = hash(vec2(mod(i.x + 1.0, 12.0), i.y));
	float c = hash(vec2(mod(i.x, 12.0), i.y + 1.0));
	float d = hash(vec2(mod(i.x + 1.0, 12.0), i.y + 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// Der Trichter schlängelt sich.
	float sway = UV.y * UV.y;
	VERTEX.x += sin(TIME * 4.3 * speed + UV.y * 5.0 + seed) * 0.35 * sway;
	VERTEX.z += cos(TIME * 3.7 * speed + UV.y * 4.0 + seed) * 0.35 * sway;
}

void fragment() {
	float turn = UV.x * 12.0 + UV.y * 7.0 + seed;
	vec2 p = vec2(turn - TIME * 16.0 * speed, UV.y * 7.0 - TIME * 3.0 * speed);
	float n = noise(p) * 0.65 + noise(vec2(p.x * 2.0, p.y * 2.3 + 7.0)) * 0.35;
	float streak = smoothstep(0.42, 0.78, n);
	// Unten (bis über die Köpfe der Gegner) nur ein paar dünne Streifen: Man muss den Haufen sehen.
	float low = smoothstep(0.16, 0.42, UV.y);
	float ends = smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.62, 1.0, UV.y));
	ALBEDO = mix(tint.rgb, hot.rgb, streak * 0.6);
	ALPHA = clamp((mix(0.0, 0.16, low) + mix(0.12, 0.5, low) * streak) * ends * fade, 0.0, 1.0);
}
