// One feather beside the other: quills of the wing and tail, coverts, the cloak over the shoulders. Light comes through the thin ones.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "crane.gdshaderinc"
varying flat float v_own;

void vertex() {
	v_aux = CUSTOM0;
	v_rest = VERTEX;
	int kind = int(CUSTOM0.z * 255.0 + 0.5);
	int part = kind & 7;
	float stiff = (kind & 8) > 0 ? 1.0 : 0.0;
	float s = CUSTOM0.x * 3.0;
	vec3 p = VERTEX, n = NORMAL, t = TANGENT;
	v_own = fract(s * 37.13 + CUSTOM0.y * 11.7 + float(kind) * 0.37);
	if (part < 2) on_wing(p, n, t, s, CUSTOM0.y, CUSTOM0.w, part == 0 ? 1.0 : -1.0, stiff);
	else {
		float shiver = sin(TIME * 11.0 + p.x * 17.0 + p.z * 5.0) * u_air.x;
		p += n * CUSTOM0.w * (u_air.y * 0.16 + shiver * 0.03);
		on_bones(p, n, t, part == 2 ? 0 : 27, 0.0);
	}
	TO_WORLD(p, n, t)
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	if (!FRONT_FACING) n = -n;
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	Skin s;
	s.c = COLOR.rgb * COLOR.rgb;
	s.ao = COLOR.a;
	float black = smoothstep(0.35, 0.12, luma(s.c));
	float across = UV.y;
	float side = sign(across);
	// barbs run outward and towards the tip; here and there they have come apart
	float slant = UV.x - abs(across) * 0.16;
	vec2 q = vec2(slant * 1.9 + v_own * 5.0, across * 0.09 + v_own * 3.0);
	float barb = texture(g_noise, q * vec2(3.0, 1.0)).r - 0.5;
	float fine = sin(slant * 210.0) * smoothstep(0.012, 0.004, fwidth(slant));
	float split = smoothstep(0.17, 0.10, abs(texture(g_noise, vec2(slant * 0.9 + v_own * 9.0, 0.3 + side * 0.2)).g - 0.52)) * smoothstep(0.45, 0.95, abs(across));
	float shaft = smoothstep(0.075, 0.035, abs(across)) * smoothstep(1.0, 0.8, v_aux.w);
	float rim = smoothstep(0.70, 1.0, abs(across)) + smoothstep(0.93, 1.0, v_aux.w);
	vec3 white = s.c * (0.95 + barb * 0.16 + fine * 0.03 - split * 0.10 + rim * 0.04);
	white = mix(white, vec3(0.60, 0.55, 0.45), shaft * 0.45);
	vec3 dark = vec3(0.019, 0.020, 0.025) * (1.0 + barb * 1.3 + fine * 0.12 + rim * 0.7 - split * 0.4);
	dark += vec3(0.010, 0.014, 0.024) * pow(abs(1.0 - abs(dot(n, rd))), 2.0) * 2.5;
	dark = mix(dark, vec3(0.050, 0.048, 0.046), shaft * 0.7);
	s.c = mix(white, dark, black);
	n = normalize(n + (t * barb * 0.35 + t * fine * 0.12 + bt * side * shaft * 0.5) * smoothstep(60.0, 15.0, d));
	s.trans = mix(0.62, 0.16, black) * (0.6 + 0.4 * smoothstep(0.2, 0.7, v_aux.w)) * (1.0 - 0.7 * shaft);
	s.rough = mix(0.78, 0.52, black);
	CRANE_LIGHT_UP(s, n)
	BASK
}
WBW_LIGHT
