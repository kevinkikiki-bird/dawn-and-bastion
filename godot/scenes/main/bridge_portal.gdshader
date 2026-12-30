shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

// The two shores share one motion. Currents tighten at the broken bridge and
// unfurl at its far end. The clock stops with the board, including in menus.
uniform bool outward;
uniform float clock;
uniform float arrival;

float band(float r, float center, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(r - center));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(0.004, fwidth(r) * 0.6);
	float angle = atan(p.y, p.x + 0.00001);
	float flow = outward ? 1.0 : -1.0;
	vec3 ink = vec3(0.035, 0.014, 0.122);
	vec3 hue = outward ? vec3(0.115, 0.97, 0.75) : vec3(0.825, 0.36, 1.0);
	float wave = 0.5 + 0.5 * cos(3.0 * angle - 12.0 * r + clock * flow * 6.2);
	float spiral = pow(wave, 3.0) * smoothstep(0.1, 0.6, r);
	float pool = 1.0 - smoothstep(0.725 - aa, 0.725 + aa, r);
	float rim = band(r, 0.674, 0.043, aa);
	float ripple = fract(0.74 * clock);
	float pulse = outward ? ripple : 1.0 - ripple;
	float tide = band(r, 0.60 + 0.34 * pulse, 0.021, aa) * sin(3.141593 * ripple);
	float arcs = smoothstep(-0.12, 0.14, cos(4.0 * angle - flow * clock * 2.9));
	float etch = band(r, 0.812, 0.021, aa) * arcs;
	vec3 deep = mix(ink, hue, 0.055 + 0.31 * spiral + 0.20 * arrival);
	vec3 color = mix(deep, hue, max(rim, max(etch, tide)));
	float glints = pow(0.5 + 0.5 * cos(4.0 * angle + flow * clock * 4.2), 6.0);
	ALBEDO = color + vec3(0.72,0.84,1.0) * (rim * (0.27 + 0.6 * glints) + 0.42 * arrival * spiral);
	ALPHA = clamp(pool * 0.92 + etch * 0.94 + tide * 0.47, 0.0, 1.0);
}
