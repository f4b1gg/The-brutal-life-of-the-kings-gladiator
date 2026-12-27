shader_type spatial;
// Stoffbanner und Fahnen des Königs: weht im Wind, das Wappen (Krone über Raute) zeichnet der Shader.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec4 cloth : source_color = vec4(0.42, 0.25, 0.47, 1.0);
uniform vec4 trim : source_color = vec4(0.85, 0.8, 0.69, 1.0);
uniform float sway = 0.12;
uniform bool flag = false;
uniform bool emblem = true;

void vertex() {
	float loose = flag ? UV.x : UV.y;
	float seed = NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 1.3;
	float wave = sin(TIME * (flag ? 5.5 : 2.0) + seed + (flag ? UV.x * 7.0 : UV.y * 4.0 + UV.x * 2.5));
	VERTEX.z += wave * sway * loose;
	if (flag) {
		VERTEX.y += sin(TIME * 3.1 + UV.x * 5.0 + seed) * sway * 0.35 * loose;
	}
}

float box(vec2 p, vec2 half_box) {
	return step(abs(p.x), half_box.x) * step(abs(p.y), half_box.y);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 p = UV - vec2(0.5, 0.42);
	float mark = 0.0;
	if (emblem) {
		float border = max(step(0.42, abs(UV.x - 0.5)) * step(abs(UV.x - 0.5), 0.46), 0.0);
		vec2 q = vec2(p.x, p.y * 1.9);
		float diamond = step(abs(q.x) + abs(q.y - 0.14), 0.2) - step(abs(q.x) + abs(q.y - 0.14), 0.13);
		float crown = box(q - vec2(0.0, -0.17), vec2(0.17, 0.03));
		for (int k = -1; k <= 1; k++) {
			vec2 c = q - vec2(float(k) * 0.14, -0.2);
			crown = max(crown, step(abs(c.x) * 2.2 - c.y * -1.0, 0.0) * 0.0 + step(abs(c.x) * 2.4 + (-c.y), 0.13) * step(c.y, 0.0));
		}
		mark = max(max(border, diamond), crown);
	}
	ALBEDO = mix(cloth.rgb * (0.85 + 0.15 * sin(UV.x * 24.0)), trim.rgb, mark);
	ROUGHNESS = 0.95;
	BACKLIGHT = cloth.rgb * 0.35;
}
