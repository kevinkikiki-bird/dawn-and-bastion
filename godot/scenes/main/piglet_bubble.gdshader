shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled;

// In an orthographic view every ray is parallel. The transparent center
// keeps the expression readable, even against the blue nighttime ocean.
void fragment() {
	vec3 n = normalize(NORMAL);
	float arc = n.x * 1.8 - n.y * 3.8 + n.z * 7.0;
	vec3 film = vec3(0.72, 0.82, 0.89) + vec3(0.27, 0.15, 0.11) * cos(arc + vec3(0.0, 2.1, 4.2));
	float edge = 1.0 - smoothstep(0.0, 0.55, n.z);
	float rim = 1.0 - smoothstep(0.15, 0.26, n.z);
	float band = smoothstep(0.35, 0.39, n.z) * (1.0 - smoothstep(0.40, 0.54, n.z));
	float sheen = smoothstep(0.70, 0.93, dot(n.xy, vec2(-0.69, 0.72)));
	float glow = smoothstep(0.54, 0.94, dot(n.xy, vec2(0.62, -0.78)));
	float glint = 1.0 - smoothstep(0.30, 1.0, length((n.xy - vec2(-0.24, 0.83)) * vec2(19.0, 22.0)));
	ALBEDO = mix(film, vec3(1.0), max(glint, sheen));
	ALPHA = clamp(0.032 + 0.40 * edge + 0.40 * rim + sheen * band + 0.64 * glow * band + glint, 0.0, 1.0);
}
