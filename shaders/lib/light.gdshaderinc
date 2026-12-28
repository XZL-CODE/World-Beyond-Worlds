// One lighting model for every solid thing: soft diffuse, a little light through thin things, a plain highlight.
// Set v_sun and v_trans in fragment(), then include this file's light() by writing WBW_LIGHT.
varying float v_sun;
varying float v_trans;

float ggx_spec(float nh, float nl, float nv, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float D = a2 / (3.14159265 * d * d);
	float k = a * 0.5;
	return D * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k)) * nl;
}
#define WBW_LIGHT void light() { \
	float nl = dot(NORMAL, LIGHT); \
	float vis = ATTENUATION * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0); \
	vec3 e = LIGHT_COLOR / 3.14159265 * vis; \
	DIFFUSE_LIGHT += e * (clamp(nl, 0.0, 1.0) + v_trans * clamp(-nl * 0.8 + 0.15, 0.0, 1.0) * 0.75); \
	if (nl > 0.0) { \
		vec3 h = normalize(VIEW + LIGHT); \
		float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0); \
		vec3 f0 = mix(vec3(f), ALBEDO, METALLIC); \
		SPECULAR_LIGHT += LIGHT_COLOR * vis * f0 * SPECULAR_AMOUNT * ggx_spec(clamp(dot(NORMAL, h), 0.0, 1.0), nl, abs(dot(NORMAL, VIEW)) + 1e-3, max(ROUGHNESS, 0.08)); \
	} \
}
