shader_type canvas_item;
render_mode unshaded;

// A single, softly defocused island beneath the entire choice. Keep the sky
// bright behind the treasures and the lower half quiet for reading.
uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.36);
	vec3 island = textureLod(scene, SCREEN_UV, 3.10).rgb;
	float darkness = smoothstep(0.52, 0.79, UV.y);
	float center = max(1.0 - length(p * vec2(1.55, 1.7)), 0.0);
	float zenith = smoothstep(0.0, 0.38, UV.y);
	vec3 blue = mix(vec3(0.036, 0.098, 0.203), vec3(0.05, 0.245, 0.38), zenith);
	blue = mix(blue, vec3(0.04, 0.084, 0.194), darkness);
	blue += vec3(0.065, 0.07, 0.095) * center;
	vec3 dusk = mix(blue, island, (0.10 + 0.23 * center) * (1.0 - darkness * 0.76));
	float ray = sin(16.0 * atan(p.x, 0.8 - p.y) + 0.06 * TIME);
	float thin = sin(42.0 * atan(p.x, 0.8 - p.y) - 0.12 * TIME);
	dusk += vec3(0.55, 0.49, 0.47) * center * (0.09 + 0.05 * ray + 0.025 * thin);
	COLOR = vec4(dusk, 0.97);
}
