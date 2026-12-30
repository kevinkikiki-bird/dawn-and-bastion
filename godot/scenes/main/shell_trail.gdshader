shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

// Each row of the strip sits on a real sample from Shell.sample(). At the
// apex it curves with the shot. The strip faces the lens even on a turn.
uniform vec3 path[9];

void vertex() {
	int i = int(round(UV.y * 8.0));
	vec3 tangent = path[max(0, i - 1)] - path[min(8, i + 1)];
	vec3 side = cross(tangent, INV_VIEW_MATRIX[2].xyz);
	side = length(side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	VERTEX = path[i] + side * ((UV.x - 0.5) * 0.36 * (1.0 - 0.96 * UV.y));
}

void fragment() {
	float v = UV.y;
	float d = abs(2.0 * UV.x - 1.0);
	float flame = (1.0 - v) * (1.0 - d);
	vec3 hue = mix(vec3(0.96, 0.064, 0.009), vec3(1.0, 0.44, 0.018), smoothstep(0.06, 0.38, flame));
	ALBEDO = mix(hue, vec3(1.0, 0.98, 0.68), smoothstep(0.32, 0.83, flame));
	ALPHA = (1.0 - smoothstep(0.07, 1.0, d)) * (1.0 - smoothstep(0.32, 1.0, v));
}
