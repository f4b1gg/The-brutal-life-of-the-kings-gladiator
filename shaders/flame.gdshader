shader_type spatial;
// Fackel-Flamme: ein Viereck, das sich immer zur Kamera dreht (nur um die Hochachse).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float power = 1.0;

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
	vec3 to_camera = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	vec3 side = normalize(vec3(to_camera.z, 0.0, -to_camera.x));
	vec3 world = NODE_POSITION_WORLD + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float seed = NODE_POSITION_WORLD.x + NODE_POSITION_WORLD.z;
	float up = 1.0 - UV.y;
	float sway = (noise(vec2(up * 2.5 - TIME * 2.6, seed)) - 0.5) * 0.55 * up;
	float x = (UV.x - 0.5 + sway) * 2.0;
	float width = mix(0.75, 0.05, pow(up, 0.8)) * smoothstep(0.0, 0.12, up);
	float body = 1.0 - smoothstep(width * 0.35, width, abs(x));
	body *= 0.65 + 0.6 * noise(vec2(UV.x * 5.0 + seed, UV.y * 4.0 + TIME * 4.5));
	vec3 color = mix(vec3(1.0, 0.24, 0.04), vec3(1.0, 0.78, 0.35), clamp(body * 1.3 - up * 0.5, 0.0, 1.0));
	ALBEDO = color * body * 2.4 * power;
	ALPHA = body;
}
