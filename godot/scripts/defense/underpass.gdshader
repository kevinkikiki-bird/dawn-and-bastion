shader_type spatial;
// A local, translucent silhouette only where a bridge or pier is between
// the real model and this orthographic camera. No scene depth readback.
render_mode unshaded, cull_back, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform vec3 bounds_min[4];
uniform vec3 bounds_max[4];
uniform int count;
varying vec3 position_world;

void vertex() {
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[2].xyz;
	vec3 inv = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), eye)) / max(abs(eye), vec3(0.00001));
	bool hidden = false;
	for (int i = 0; i < count; i++) {
		vec3 a = (bounds_min[i] - position_world) * inv;
		vec3 b = (bounds_max[i] - position_world) * inv;
		vec3 near_edge = min(a, b);
		vec3 far_edge = max(a, b);
		float start = max(near_edge.x, max(near_edge.y, near_edge.z));
		float end = min(far_edge.x, min(far_edge.y, far_edge.z));
		hidden = hidden || (end >= max(start, 0.08));
	}
	if (!hidden) {
		discard;
	}
	float rim = 1.0 - smoothstep(0.0, 0.68, abs(dot(NORMAL, VIEW)));
	ALBEDO = mix(vec3(0.060, 0.062, 0.18), vec3(0.50, 1.00, 1.00), rim);
	ALPHA = 0.68 + 0.24 * rim;
}
