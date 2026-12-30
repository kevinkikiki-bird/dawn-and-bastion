shader_type canvas_item;
render_mode blend_mix;

// Fairytale miniature nautical atlas ocean background (100% opaque, zero external textures).
// - Smooth spatial peacock-blue to luminous sky-turquoise depth + organic interlacing shoals.
// - Light, airy, discontinuous short sunlit wave dashes & subtle micro-glints (no long ribbons, no dots).
// - Butter-smooth dithered top (~98px) & bottom (~140px) darkening gradients for crisp white HUD text
//   with zero 8-bit banding.

uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform float time_sec = 0.0;
uniform float pan_offset = 0.0;

uniform vec4 col_center : source_color = vec4(0.18, 0.72, 0.76, 1.0);
uniform vec4 col_mid : source_color = vec4(0.08, 0.48, 0.63, 1.0);
uniform vec4 col_deep : source_color = vec4(0.05, 0.30, 0.49, 1.0);
uniform vec4 col_vignette : source_color = vec4(0.028, 0.135, 0.265, 1.0);
uniform vec4 col_shoal : source_color = vec4(0.32, 0.84, 0.81, 1.0);
uniform vec4 col_glint : source_color = vec4(0.96, 0.995, 1.0, 1.0);
uniform vec2 shoal_shift = vec2(0.0, 0.0);
uniform float wave_tint_warmth = 0.18;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	float v = vnoise(p) * 0.64;
	v += vnoise(p * 2.07 + vec2(13.4, -7.2)) * 0.36;
	return v;
}

float fbm3(vec2 p) {
	float v = vnoise(p) * 0.54;
	v += vnoise(p * 2.05 + vec2(7.1, 11.3)) * 0.30;
	v += vnoise(p * 4.13 + vec2(-9.4, 5.8)) * 0.16;
	return v;
}

void fragment() {
	vec2 uv = UV;
	float aspect = max(viewport_size.x / max(viewport_size.y, 1.0), 0.5);
	vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);

	// 1. Broad luminous peacock-blue to sky-turquoise depth gradient
	float radial = length(p * vec2(0.74, 1.10));
	float center_mask = 1.0 - smoothstep(0.06, 0.94, radial);
	vec3 sea = mix(col_deep.rgb, col_mid.rgb, smoothstep(1.04, 0.26, radial));
	sea = mix(sea, col_center.rgb, pow(center_mask, 1.25) * 0.74);

	// 2. Organic interlacing shoal currents & deep sea troughs (painterly nautical depth)
	//    pan_offset gently slides shoals & surface ripples horizontally during continuous chart panning
	//    while keeping screen-anchored depth glow & edge vignettes 100% seamless full-bleed.
	vec2 drift_a = vec2(time_sec * 0.011, -time_sec * 0.006);
	vec2 drift_b = vec2(-time_sec * 0.008, time_sec * 0.009);
	vec2 pan_shoal = vec2(pan_offset, 0.0);
	vec2 warp_uv = p * 2.35 + shoal_shift + pan_shoal;
	vec2 warp = vec2(
		fbm2(warp_uv * 0.85 + drift_a) - 0.5,
		fbm2(warp_uv * 0.85 + vec2(4.7, -3.2) + drift_b) - 0.5
	);
	float shoal_field = fbm3(warp_uv + warp * 0.92 + drift_a * 0.5);
	float current_flow = fbm2(vec2((p.x + pan_offset * 0.42) * 1.55 - p.y * 1.10, p.y * 2.25 + (p.x + pan_offset * 0.42) * 0.72) + shoal_shift * 0.7 + drift_b);

	float shoal_zone = smoothstep(0.98, 0.16, radial);
	float shoal_a = smoothstep(0.46, 0.76, shoal_field) * shoal_zone;
	float shoal_b = smoothstep(0.51, 0.80, current_flow) * shoal_zone * 0.50;
	float deep_trough = smoothstep(0.43, 0.17, shoal_field);

	sea = mix(sea, col_deep.rgb * 0.88, deep_trough * 0.30);
	sea = mix(sea, col_shoal.rgb, clamp(shoal_a * 0.38 + shoal_b * 0.24, 0.0, 0.48));

	// Gentle sunlit diagonal wash across open central sea
	float sun_diag = smoothstep(1.06, -0.58, p.x * 0.56 + p.y * 0.82);
	sea += vec3(0.030, 0.050, 0.042) * sun_diag * center_mask * (0.72 + wave_tint_warmth);

	// Ultra-subtle broken bathymetric depth contour wisps
	float contour_line = 1.0 - smoothstep(0.0, 0.0085, abs(shoal_field - 0.56));
	float contour_break = smoothstep(0.40, 0.72, vnoise(p * 4.8 + shoal_shift + pan_shoal * 1.6));
	sea = mix(sea, col_glint.rgb, contour_line * contour_break * smoothstep(0.86, 0.26, radial) * 0.065);

	// 3. Light, discontinuous short sunlit wave dashes & delicate micro-glints
	//    (high longitudinal break frequency -> short ~24-52px strokes, NEVER long horizontal stripes!)
	vec2 p_wave = p + vec2(pan_offset * 0.56, 0.0);
	vec2 q = p_wave + vec2(fbm2(p_wave * 3.8 + drift_a) - 0.5, fbm2(p_wave * 3.8 + vec2(9.2, -4.1) + drift_b) - 0.5) * 0.14;

	// Short gently curved foam dashes (tilted slightly with current, broken frequently along X)
	float dash_y1 = sin(q.y * 54.0 + sin(q.x * 9.5 + time_sec * 0.18) * 0.85 - time_sec * 0.20);
	float thin1 = smoothstep(0.968, 0.996, dash_y1);
	float seg1 = smoothstep(0.68, 0.88, vnoise(vec2(q.x * 18.5 + time_sec * 0.14, q.y * 14.0 + 3.1)));
	float group1 = smoothstep(0.46, 0.72, vnoise(p_wave * 3.2 + vec2(-2.4, 5.1)));
	float tw1 = 0.52 + 0.48 * sin(time_sec * 1.9 + q.x * 12.0 + q.y * 9.0);

	// Secondary delicate shorter ripple strokes offset at a subtle angle
	vec2 q2 = vec2(q.x * 0.97 + q.y * 0.16, -q.x * 0.16 + q.y * 0.97);
	float dash_y2 = sin(q2.y * 74.0 + cos(q2.x * 13.0 - time_sec * 0.14) * 0.70 + time_sec * 0.16);
	float thin2 = smoothstep(0.976, 0.998, dash_y2);
	float seg2 = smoothstep(0.73, 0.91, vnoise(vec2(q2.x * 24.0 - time_sec * 0.10, q2.y * 19.0 - 6.4)));
	float tw2 = 0.45 + 0.55 * sin(time_sec * 2.5 - q2.x * 15.0 + q2.y * 11.0);

	// Tiny sunlit water glints concentrated softly on shallow sunlit banks (never uniform dots)
	float glint_field = vnoise(vec2(q.x * 36.0 + time_sec * 0.18, q.y * 58.0 - time_sec * 0.10));
	float micro_spark = smoothstep(0.895, 0.968, glint_field) * smoothstep(0.42, 0.74, shoal_field) * tw2;

	float open_band = smoothstep(0.12, 0.23, uv.y) * smoothstep(0.84, 0.72, uv.y);
	float open_side = smoothstep(0.03, 0.11, uv.x) * smoothstep(0.97, 0.89, uv.x);
	float wave_acc = (thin1 * seg1 * group1 * tw1 * 0.28 + thin2 * seg2 * tw2 * 0.20 + micro_spark * 0.22) * open_band * open_side;
	vec3 glint_col = mix(col_glint.rgb, vec3(1.0, 0.98, 0.90), wave_tint_warmth * 0.35);
	sea = mix(sea, glint_col, clamp(wave_acc, 0.0, 0.34));

	// 4. Silky continuous top (~98px) & bottom (~140px) darkening gradients (NO rectangular overlay steps!)
	float py = uv.y * viewport_size.y;
	float top_t = 1.0 - smoothstep(0.0, 150.0, py);
	float bot_t = 1.0 - smoothstep(0.0, 185.0, viewport_size.y - py);
	float side_soft = smoothstep(0.50, 0.96, length((uv - 0.5) * vec2(1.18, 0.96)));

	float top_dark = top_t * top_t * 0.68;
	float bot_dark = bot_t * bot_t * 0.72;
	float edge_dark = clamp(max(max(top_dark, bot_dark), side_soft * 0.26), 0.0, 0.78);
	sea = mix(sea, col_vignette.rgb, edge_dark);

	// Subtle per-pixel triangular-ish dither (+/- 0.55 / 255) to eliminate 8-bit gradient banding completely
	float dither = (hash21(FRAGCOORD.xy) - 0.5) * (1.1 / 255.0);
	sea = clamp(sea + vec3(dither), vec3(0.0), vec3(1.0));

	// Guarantee 100% opaque output on every frame
	COLOR = vec4(sea, 1.0);
}
