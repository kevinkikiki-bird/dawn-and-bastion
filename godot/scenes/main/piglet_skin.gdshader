shader_type spatial;

// Vertex paint comes from the same sRGB palette as the rest of the toy.
void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4));
	}
}

void fragment() {
	// A soft fill in view space stays on the face through a somersault.
	// It contributes only to this skin, even beside a dark pier or lantern.
	vec3 n = normalize(NORMAL);
	float fill = smoothstep(-0.5, 1.0, dot(n, vec3(-0.36, 0.62, 0.70)));
	float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.76;
	EMISSION = COLOR.rgb * (0.21 + 0.26 * fill) + vec3(0.26, 0.12, 0.07) * rim;
}
