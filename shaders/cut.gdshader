shader_type spatial;
// Ein Schnitt in der Luft oder ein Stück Blitz: schmal, an den Enden spitz, innen weiß, außen farbig.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying vec4 tint;

void vertex() {
	tint = INSTANCE_CUSTOM;
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float taper = max(0.03, pow(sin(clamp(UV.x, 0.0, 1.0) * PI), 0.55));
	float glow = 1.0 - smoothstep(0.0, 1.0, across / taper);
	float core = 1.0 - smoothstep(0.0, 0.3, across / taper);
	ALBEDO = tint.rgb * glow * glow * 1.5 + vec3(core) * 1.5;
	ALPHA = clamp(tint.a * (glow * glow + core), 0.0, 1.0);
}
