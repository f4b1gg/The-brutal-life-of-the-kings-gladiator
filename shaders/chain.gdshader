shader_type spatial;
// Kette: ein langer dünner Quader, aus dem der Shader Glieder ausschneidet. Die Glieder bleiben gleich
// groß, egal wie weit der Quader gestreckt ist.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(0.42, 0.43, 0.46, 1.0);
uniform float link = 0.055;

varying float along;
varying vec3 local_pos;

void vertex() {
	along = VERTEX.z * length(MODEL_MATRIX[2].xyz);
	local_pos = VERTEX;
}

void fragment() {
	float cell = fract(along / link);
	bool upright = abs(NORMAL.x) > 0.5;
	float across = abs(UV.y - 0.5);
	float ring = max(step(0.8, cell), step(cell, 0.2));
	if (ring < 0.5 && fract(floor(along / link) * 0.5) < 0.25 && (cell > 0.34 && cell < 0.66)) {
		discard;
	}
	ALBEDO = albedo.rgb * (0.55 + 0.6 * abs(cell - 0.5) * 2.0);
	METALLIC = 0.7;
	ROUGHNESS = 0.4;
}
