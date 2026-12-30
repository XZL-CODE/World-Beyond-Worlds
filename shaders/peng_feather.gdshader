// The feathers of Peng: slate that pales towards the edge like a printer's gradation, with stars from the sea caught in them.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "peng.gdshaderinc"

void vertex() {
	v_aux = CUSTOM0;
	v_rest = VERTEX;
	vec3 p = VERTEX, n = NORMAL, t = TANGENT;
	float who = floor(v_aux.y * 4.0 + 0.5), s = v_aux.x, along = v_aux.z;
	float from = 0.0;
	vec3 root = vec3(0.0), old = root, x = n, y = t;
	bool young = u_change < 1.5;
	if (who < 0.5) {
		float side = sign(p.x);
		if (young) {
			root = (SHOULDER + way(s, ELBOW, WRIST, TIP)) * vec3(side, 1.0, 1.0);
			old = fin_line(s, side);
			on_wing(root, x, y, s, 0.0, 0.0);
			bend(old, x, y, s, 1.0);
			root = mix(old, root, turned(0.0, s, 1.0));
			from = 0.20 + 0.36 * s + 0.07 * v_aux.w;
			old = (SHOULDER + way(s, ELBOW, WRIST, TIP)) * vec3(side, 1.0, 1.0);
			on_wing(old, x, y, s, 0.0, 0.0);
		}
		on_wing(p, n, t, s, along, 1.0);
	} else if (who < 1.5) {
		if (young) {
			root = vec3((s - 0.5) * 9.0, 0.62, 19.5);
			old = vec3(0.0, FAN.y, FAN.z + 0.8);
			bend(root, x, y, 0.0, 0.0);
			root = mix(root, old, turned(16.0, 0.0, 0.0));
			from = 0.30 + 0.30 * abs(s * 2.0 - 1.0) + 0.05 * v_aux.w;
		}
		on_tail(p, n, t, s, along);
	} else {
		float a = TIME * (1.1 + v_aux.w) + v_aux.w * 40.0;
		float lift = along * along;
		if (who > 2.5) {
			p += vec3(sin(a) * 0.30, cos(a * 0.7) * 0.22 + u_neck.w, 0.0) * lift;
			on_neck(p, n, t);
		} else {
			int i = p.x > 0.0 ? 1 : 4;
			p.y += lift * (max(u_wing[i].x, 0.0) * 7.0 + 0.10 * sin(a * 0.6)) * (1.0 - u_wing[i - 1].w);
		}
		root = old = vec3(p.x * 0.9, p.y - 0.4, p.z);
		from = who > 2.5 ? 0.62 : 0.42 + 0.1 * v_aux.w;
	}
	v_light = 0.0;
	if (young) {
		float g = smoothstep(from, from + 0.26, u_change);
		p = root + (p - old) * g;
		v_light = still_light(from);
	}
	VERTEX = p; NORMAL = n; TANGENT = t;
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	v_t = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	if (in_the_way(v_pos, eye, FRAGCOORD.xy)) discard;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	bool below = !FRONT_FACING;
	if (below) n = -n;
	float along = v_aux.z, vane = UV.y, own = v_aux.w;
	float near = smoothstep(70.0, 14.0, d);
	Skin s;
	s.c = COLOR.rgb * COLOR.rgb;
	s.ao = COLOR.a;
	s.rough = 0.74;
	// barbs run out from the quill and forward to the tip
	vec2 q = vec2(UV.x - abs(vane) * 0.8, vane);
	float barb = texture(g_noise, vec2(q.x * 1.7, own * 7.0 + sign(vane) * 0.3 + vane * 0.05)).r;
	float fine = texture(g_noise, vec2(q.x * 6.1, own * 3.0 + vane * 0.12)).g;
	float wash = texture(g_noise, v_rest.xz * 0.045 + own * 0.03).r;
	s.c *= (0.72 + 0.56 * wash) * mix(1.0, 0.70 + 0.36 * barb + 0.24 * fine, 0.35 + 0.65 * near);
	float quill = smoothstep(0.055, 0.02, abs(vane)) * smoothstep(1.0, 0.8, along) * near;
	s.c = mix(s.c, s.c * 0.45 + vec3(0.05, 0.048, 0.042), quill * 0.6);
	if (below) s.c = mix(s.c, vec3(0.30, 0.31, 0.30), 0.45);
	// the vane before it lies on this one
	s.ao *= mix(1.0, 0.62, smoothstep(0.35, 1.0, vane) * smoothstep(0.95, 0.4, along) * (below ? 0.0 : 1.0));
	n = normalize(n + (t * (barb - 0.5) * 0.10 + bt * (fine - 0.5) * 0.16 + bt * sign(vane) * smoothstep(0.0, 0.25, abs(vane)) * 0.10) * near);
	// stars: few, in drifts, most of them far out
	vec2 at = v_rest.xz + own * 0.7;
	float drift = smoothstep(0.50, 0.70, texture(g_noise, v_rest.xz * 0.021 + 0.2).b * 0.6 + wash * 0.4);
	vec2 cell = floor(at / 0.9);
	vec2 h = hash22(cell + 17.0);
	float wide = length((fract(at / 0.9) - 0.2 - 0.6 * h) * 0.9);
	float big = pow(hash12(cell + 31.0), 6.0);
	float w = 0.05 + 0.09 * big + 0.0006 * d;
	float lit = (exp(-wide * wide / (w * w)) + 0.12 * exp(-wide / (w * 2.8))) * step(hash12(cell + 23.0), 0.10 + 0.42 * drift) * (0.4 + 1.6 * big);
	float beat = hash12(cell + 2.0) * 6.28;
	lit *= (0.7 + 0.3 * sin(TIME * 0.6 + beat)) * smoothstep(0.15, 0.6, along + drift * 0.3);
	vec3 star = mix(vec3(0.42, 0.72, 1.0), vec3(1.0, 0.84, 0.56), step(4.2, beat));
	s.c = mix(s.c, vec3(0.55, 0.62, 0.60), sat(lit) * 0.3);
	s.glow = star * lit * (0.10 + 0.95 * g_lamps * g_lamps);
	// feathers of light, before they are feathers
	float line = pow(max(1.0 - abs(vane), 0.0), 3.0);
	vec3 dawn = mix(vec3(1.0, 0.70, 0.36), vec3(0.50, 0.76, 1.0), smoothstep(0.1, 0.9, along + (barb - 0.5) * 0.5));
	s.glow += dawn * v_light * (0.45 + 1.9 * line + 1.2 * smoothstep(0.75, 1.0, along)) * (0.7 + 0.6 * barb);
	s.trans = 0.42;
	s.ao = s.ao / (1.0 - 0.45 * luma(s.c) * (1.0 - s.ao));
	WHALE_LIGHT_UP(s, n, n)
	BASK
}
WBW_LIGHT
