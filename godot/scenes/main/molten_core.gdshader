shader_type spatial;
render_mode unshaded, fog_disabled;

// A lacquer-red edge keeps a tiny round visible above sand and lit stone.
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 lava = mix(vec3(0.82, 0.038, 0.005), vec3(1.0, 0.48, 0.016), smoothstep(0.1, 0.66, facing));
	float hot = smoothstep(0.52, 0.9, facing + 0.19 * NORMAL.y);
	ALBEDO = mix(lava, vec3(1.0, 0.976, 0.615), hot);
}
