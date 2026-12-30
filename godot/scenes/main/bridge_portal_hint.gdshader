shader_type spatial;
// The opaque heart of the real portal paints over this guide. When an upper
// deck hides the pool, leave just a broken outline at the lower lip.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform bool outward;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(0.005, fwidth(r) * 0.55);
	float d = abs(r - 0.601);
	float edge = 1.0 - smoothstep(0.102 - aa, 0.102 + aa, d);
	float ring = 1.0 - smoothstep(0.047 - aa, 0.047 + aa, d);
	float arcs = smoothstep(-0.65, -0.29, cos(8.0 * atan(p.y, p.x + 0.0001)));
	vec3 hue = outward ? vec3(0.18, 1.0, 0.82) : vec3(0.98, 0.54, 1.0);
	ALBEDO = mix(vec3(0.036, 0.018, 0.13), hue, ring);
	ALPHA = edge * arcs * 0.84;
}
