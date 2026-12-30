shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_lambert, specular_schlick_ggx;

// Stylized coastal ocean shader for Godot 4.3 Mobile (Bad North / Thronefall inspired).
// Uses a baked 2D shoreline SDF texture + analytic distant-buoy rings (zero dependency on
// `hint_depth_texture`, so Forward Mobile MSAA 2X / 4X renders identically without white-out).

uniform sampler2D coast_sdf : filter_linear, repeat_disable;
uniform float sdf_bounds_half = 16.0;
uniform float sdf_max_dist = 8.0;
uniform float use_coast_sdf = 1.0;

// Optional analytic distant buoys (xy = world xz, z = hull radius; z <= 0 disables)
uniform vec3 buoy_0 = vec3(0.0, 0.0, 0.0);
uniform vec3 buoy_1 = vec3(0.0, 0.0, 0.0);
uniform vec3 buoy_2 = vec3(0.0, 0.0, 0.0);

// Daytime palette: luminous jade-mint shoal -> breezy lagoon -> soft peacock blue (#18658a -> #124c72)
uniform vec3 day_shallow : source_color = vec3(0.28, 0.79, 0.69);
uniform vec3 day_shoal_mid : source_color = vec3(0.17, 0.63, 0.65);
uniform vec3 day_mid : source_color = vec3(0.115, 0.49, 0.60);
uniform vec3 day_deep : source_color = vec3(0.095, 0.396, 0.541);
uniform vec3 day_edge : source_color = vec3(0.071, 0.298, 0.447);
uniform vec3 day_foam : source_color = vec3(0.95, 0.98, 0.95);
uniform vec3 day_glint : source_color = vec3(1.0, 0.93, 0.72);

// Nighttime palette: cool aqua shoal -> deep indigo ocean -> fine silver wave glints
uniform vec3 night_shallow : source_color = vec3(0.05, 0.27, 0.38);
uniform vec3 night_shoal_mid : source_color = vec3(0.03, 0.17, 0.30);
uniform vec3 night_mid : source_color = vec3(0.018, 0.10, 0.22);
uniform vec3 night_deep : source_color = vec3(0.008, 0.05, 0.14);
uniform vec3 night_edge : source_color = vec3(0.005, 0.028, 0.085);
uniform vec3 night_foam : source_color = vec3(0.42, 0.60, 0.72);
uniform vec3 night_glint : source_color = vec3(0.74, 0.89, 1.0);

uniform float night_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec2 island_center = vec2(0.0, 0.0);
uniform float deep_radius = 13.5;

// Localized shore lantern / landmark water reflections at night (xyz = world pos, w = reach)
uniform vec4 warm_glow_0 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 warm_glow_1 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 warm_glow_2 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 warm_glow_3 = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 cool_glow_0 = vec4(0.0, 0.0, 0.0, 0.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.09 + vec2(11.7, 6.3)) * 0.35;
}

float lantern_shimmer(vec2 wp, vec4 glow, float ripple_band) {
	if (glow.w <= 0.01) {
		return 0.0;
	}
	float dist = length(wp - glow.xz);
	float falloff = 1.0 - smoothstep(0.15, glow.w, dist);
	falloff *= falloff;
	return falloff * (0.58 + 0.42 * ripple_band);
}

float buoy_ring_foam(vec2 wp, vec3 buoy, float chip_mask) {
	if (buoy.z <= 0.001) {
		return 0.0;
	}
	float d = max(0.0, length(wp - buoy.xy) - buoy.z);
	// Crisp delicate waterline collar + faint breathing outer ripple (no fat island halo)
	float collar = (1.0 - smoothstep(0.01, 0.12, d)) * mix(0.45, 1.0, chip_mask);
	float pulse = fract(d * 2.2 - TIME * 0.28);
	float ripple = smoothstep(0.04, 0.12, pulse) * (1.0 - smoothstep(0.12, 0.24, pulse))
		* smoothstep(0.06, 0.14, d) * (1.0 - smoothstep(0.26, 0.50, d)) * 0.55;
	return clamp(collar * 0.85 + ripple, 0.0, 0.90);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.72;
	float swell = sin(wp.x * 0.38 + wp.z * 0.22 + t) * 0.018
		+ cos(wp.x * 0.20 - wp.z * 0.44 - t * 0.80) * 0.014;
	VERTEX.y += swell;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float radial = length(wp - island_center);

	// 1. Sample baked 2D shoreline SDF (100% MSAA-independent in Godot 4.3 Forward Mobile).
	vec2 sdf_uv = (wp + vec2(sdf_bounds_half)) / (sdf_bounds_half * 2.0);
	float in_bounds = step(0.0, sdf_uv.x) * step(sdf_uv.x, 1.0) * step(0.0, sdf_uv.y) * step(sdf_uv.y, 1.0);
	float sdf_sample = texture(coast_sdf, clamp(sdf_uv, vec2(0.004), vec2(0.996))).r * sdf_max_dist;
	float coast_dist = mix(sdf_max_dist, sdf_sample, in_bounds * use_coast_sdf);

	// 2. Layered organic ocean currents (slow broad undulating swells, no grid patterns).
	vec2 drift_a = wp * 0.26 + vec2(TIME * 0.06, -TIME * 0.042);
	vec2 drift_b = wp * 0.58 + vec2(-TIME * 0.048, TIME * 0.068);
	float current_broad = fbm2(drift_a);
	float current_mid = vnoise(drift_b + vec2(current_broad * 1.5, -current_broad * 1.2));
	float tide_flow = mix(current_broad, current_mid, 0.45);

	// Painterly stepped/soft current bands across the open sea (prevents flat single-color fill)
	float band_wave = sin((wp.x * 0.34 + wp.y * 0.24) + current_broad * 3.8 - TIME * 0.36) * 0.5 + 0.5;
	float current_highlight = smoothstep(0.46, 0.84, mix(tide_flow, band_wave, 0.45));

	// 3. Multi-band water depth coloration: bright jade-mint shoal -> turquoise -> deep blue -> dark edge.
	float shoal_warp = (current_broad - 0.5) * 0.80;
	float d_shoal = max(0.0, coast_dist + shoal_warp);
	float near_jade = 1.0 - smoothstep(0.10, 1.55, d_shoal);
	float mid_shoal = 1.0 - smoothstep(0.85, 3.35, d_shoal);
	float open_sea_t = smoothstep(1.50, 4.80, coast_dist + shoal_warp * 0.65);
	float radial_t = smoothstep(2.0, deep_radius, radial + shoal_warp * 1.7);
	float deep_t = clamp(max(radial_t, open_sea_t * 0.80), 0.0, 1.0);
	float screen_edge = smoothstep(0.38, 0.80, length(SCREEN_UV - vec2(0.5)));

	vec3 c_shallow = mix(day_shallow, night_shallow, night_mix);
	vec3 c_shoal_mid = mix(day_shoal_mid, night_shoal_mid, night_mix);
	vec3 c_mid = mix(day_mid, night_mid, night_mix);
	vec3 c_deep = mix(day_deep, night_deep, night_mix);
	vec3 c_edge = mix(day_edge, night_edge, night_mix);
	vec3 c_foam = mix(day_foam, night_foam, night_mix);
	vec3 c_glint = mix(day_glint, night_glint, night_mix);

	vec3 water_col = mix(c_mid, c_deep, deep_t);
	water_col = mix(water_col, c_shoal_mid, mid_shoal * 0.85);
	water_col = mix(water_col, c_shallow, near_jade * 0.92);

	// Multiplicative current shading + gentle positive sunlit lift (never subtracts below 0 in linear space)
	float swell_mul = mix(0.90, 1.14, current_highlight);
	water_col *= mix(1.0, swell_mul, 1.0 - screen_edge * 0.45);
	vec3 lift_tint = mix(vec3(0.012, 0.038, 0.044), vec3(0.005, 0.016, 0.028), night_mix);
	water_col += lift_tint * smoothstep(0.55, 0.95, current_highlight) * (1.0 - screen_edge * 0.55);
	// Soft refined outer sea framing (smooth peacock-blue transition by day, deep indigo by night)
	water_col = mix(water_col, c_edge, clamp(screen_edge * 0.32 + deep_t * 0.14, 0.0, 0.42));

	// 4. Double-layer broken shoreline foam & crisp slow ebbing surf waves.
	float coast_wobble = (current_mid - 0.5) * 0.22 + sin(TIME * 1.15 + current_broad * 4.5) * 0.045;
	float d_foam = max(0.0, coast_dist + coast_wobble);

	// Inner creamy contact foam with organic fine notches/breaks hugging cliffs, piers, stilts & rocks
	float shore_chip = vnoise(wp * 3.1 + vec2(TIME * 0.12, -TIME * 0.10)) * 0.62
		+ vnoise(wp * 6.6 - vec2(TIME * 0.18, TIME * 0.15)) * 0.38;
	float chip_mask = smoothstep(0.24, 0.56, shore_chip);
	float contact_foam = (1.0 - smoothstep(0.03, 0.22, d_foam)) * mix(0.26, 1.0, chip_mask);
	// Analytic delicate foam collars & micro-ripples around distant buoys (MSAA-safe)
	float buoy_foam = max(buoy_ring_foam(wp, buoy_0, chip_mask),
		max(buoy_ring_foam(wp, buoy_1, chip_mask), buoy_ring_foam(wp, buoy_2, chip_mask)));
	contact_foam = max(contact_foam, buoy_foam);

	// Dual staggered slow-receding crisp painterly surf ribbons (ebbing gently off the shoreline)
	float surf_d = max(0.0, coast_dist + (current_broad - 0.5) * 0.46 + (current_mid - 0.5) * 0.18);
	float p1 = fract(surf_d * 0.66 - TIME * 0.14);
	float p2 = fract(surf_d * 0.66 - TIME * 0.14 + 0.5);
	float w1_arc = smoothstep(0.03, 0.058, p1) * (1.0 - smoothstep(0.058, 0.112, p1));
	float w2_arc = smoothstep(0.03, 0.058, p2) * (1.0 - smoothstep(0.058, 0.112, p2)) * 0.66;
	float surf_env = smoothstep(0.15, 0.30, coast_dist) * (1.0 - smoothstep(0.76, 1.50, coast_dist));
	float surf_lace = smoothstep(0.38, 0.64, vnoise(wp * 1.65 - vec2(TIME * 0.11, TIME * 0.09)));
	float outer_foam = (w1_arc + w2_arc) * surf_env * surf_lace * 0.86;

	float total_foam = clamp(contact_foam + outer_foam, 0.0, 0.94);
	water_col = mix(water_col, c_foam, total_foam);

	// 5. Fine, narrow, view-horizontal sunlit gold (day) / cool silver (night) ripple glints.
	// Project world XZ onto camera-right / camera-forward so shimmer threads stay gracefully
	// horizontal across all four isometric quadrants Q0..Q3 (no vertical rain streaks or blobs).
	vec2 cam_right = normalize(INV_VIEW_MATRIX[0].xz + vec2(1e-5, 0.0));
	vec2 cam_fwd = vec2(-cam_right.y, cam_right.x);
	vec2 streak_uv = vec2(dot(wp, cam_right), dot(wp, cam_fwd));
	float streak_a = vnoise(streak_uv * vec2(0.88, 7.4) + vec2(TIME * 0.16, -TIME * 0.32));
	float streak_b = vnoise(streak_uv * vec2(1.40, 11.0) + vec2(-TIME * 0.14, TIME * 0.26));
	float thin_crest = smoothstep(0.73, 0.91, streak_a * 0.56 + streak_b * 0.44);
	// Gate streaks into sparse, tasteful sunlit tide patches
	float patch_gate = smoothstep(0.54, 0.80, current_highlight) * (1.0 - screen_edge * 0.68);
	float glint_mask = thin_crest * patch_gate * (1.0 - total_foam * 0.90);
	float glint_strength = mix(0.36, 0.30, night_mix) * glint_mask;

	// 6. Nighttime warm shore lantern & cool Star Core water reflections rippled along thin crests.
	float ref_ripple = smoothstep(0.30, 0.78, mix(streak_a, current_mid, 0.45));
	float warm_ref = 0.0;
	warm_ref += lantern_shimmer(wp, warm_glow_0, ref_ripple);
	warm_ref += lantern_shimmer(wp, warm_glow_1, ref_ripple);
	warm_ref += lantern_shimmer(wp, warm_glow_2, ref_ripple);
	warm_ref += lantern_shimmer(wp, warm_glow_3, ref_ripple);
	warm_ref = clamp(warm_ref, 0.0, 1.0) * night_mix;
	float cool_ref = lantern_shimmer(wp, cool_glow_0, ref_ripple) * night_mix;

	vec3 warm_col = vec3(1.0, 0.69, 0.27);
	vec3 cool_col = vec3(0.28, 0.82, 1.0);
	water_col = mix(water_col, warm_col, warm_ref * 0.30);
	water_col = mix(water_col, cool_col, cool_ref * 0.24);

	ALBEDO = water_col;
	ROUGHNESS = 0.78;
	SPECULAR = 0.12;
	METALLIC = 0.0;
	EMISSION = c_glint * glint_strength
		+ c_foam * (total_foam * mix(0.05, 0.11, night_mix))
		+ warm_col * (warm_ref * 0.34)
		+ cool_col * (cool_ref * 0.26);

	// Translucent mint-jade shallows revealing submerged beaches & piers; fully opaque open sea
	// beyond coast_dist >= 1.45 so the sky/ground horizon never bleeds through deep water.
	ALPHA = clamp(mix(0.84, 1.0, smoothstep(0.06, 1.45, coast_dist)) + total_foam * 0.16, 0.84, 1.0);
}
