// Wings of thin silk: painted with ink veins and new moons in art/moth_moon.png, lit through from behind.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "moth_moon.gdshaderinc"
uniform sampler2D u_paint : filter_linear_mipmap_anisotropic, repeat_disable;

mat2 spin(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }
float beat(float f) { return sin(f + 0.42 * sin(f)); }

// where a point of the flat wing is: at is metres from the middle of the body, and along it. Answers in the space of the right wing
vec3 sheet(vec2 at, float hind, vec2 raised) {
	vec3 h = mix(FORE, HIND, hind);
	vec2 q = at - h.xz;
	float tail = hind * clamp((at.y - 6.6) / 8.7, 0.0, 1.0);
	// not yet unfolded: small, soft and creased, the parts far out last
	float o = mix(u_open.x, u_open.y, hind);
	float far = clamp(length(q) / 9.5, 0.0, 1.0);
	float open = smoothstep(0.0, 1.0, clamp(o * 1.8 - far * 0.8, 0.0, 1.0));
	float shut = 1.0 - open;
	q -= (at - vec2(4.9, 6.6)) * (1.0 - u_open.z) * smoothstep(0.0, 0.12, tail) * 0.94;
	vec2 flat_q = q;
	q *= mix(vec2(0.13, 0.17), vec2(1.0), open);
	float crease = sin(flat_q.x * 2.9 + flat_q.y * 1.3) * sin(flat_q.y * 3.7 - flat_q.x * 0.9) + 0.6 * sin(flat_q.x * 6.1 - flat_q.y * 2.3) + 0.5 * sin(flat_q.y * 7.9 + flat_q.x);
	float y = crease * 0.115 * shut * (0.25 + open * 2.6) * smoothstep(0.0, 1.0, abs(flat_q.x));
	// a hollow between the veins and a curve from front to back
	y += 0.05 * sin(q.x * 1.05 + 0.4) * open + 0.012 * q.x * q.x * (0.35 + 0.65 * (1.0 - u_open.w));
	float r = max(q.x, 0.0);
	float phase = u_beat.x - u_beat.z * hind;
	float late = phase - u_beat.y * r - 0.05 * max(q.y, 0.0) * hind;
	float a = raised.x + raised.y * beat(late);
	// raised wings are drawn back, so that whoever sits between them has a free view
	q = spin(0.05 + 0.34 * clamp(a, 0.0, 1.2)) * q;
	q.x = mix(q.x, max(q.x, 0.0), 0.8);
	// the hem follows the front edge
	float chord = hind > 0.5 ? max(q.y, 0.0) : q.y + 0.6 + 0.2 * r;
	y += -chord * u_beat.w * raised.y * cos(late) * smoothstep(0.0, 3.0, r) * (1.0 - 0.7 * tail);
	a *= 1.0 - 0.72 * tail * u_tail.y;
	vec3 p = vec3(q.x * cos(a) - y * sin(a), q.x * sin(a) + y * cos(a), q.y);
	float wave = u_tail.z - tail * 4.6;
	p.y += tail * u_tail.w * (0.30 + 0.70 * tail) * sin(wave) - tail * tail * 0.9 * u_tail.y;
	p.x += tail * u_tail.w * 0.45 * cos(wave * 0.63 + 1.0) - tail * 1.3 * u_tail.y;
	return h + p;
}

// into the world, and not through the snow
vec3 out_there(vec3 p, float side, float swing, mat4 m, float near) {
	p.x = p.x * side + swing;
	vec3 w = (m * vec4(p, 1.0)).xyz;
	float bed = land_y(w.xz) + near;
	return vec3(w.x, w.y > bed + 0.5 ? w.y : bed + 0.5 * exp((w.y - bed - 0.5) * 2.0), w.z);
}

void vertex() {
	v_aux = CUSTOM0;
	float side = sign(VERTEX.x);
	float hind = step(0.5, CUSTOM0.w);
	vec4 set = hind > 0.5 ? u_hind : u_wing;
	vec2 raised = side > 0.0 ? set.xy : set.zw;
	vec2 at = vec2(abs(VERTEX.x), VERTEX.z);
	float swing = hind * u_tail.x * pow(clamp((at.y - 3.0) / 12.0, 0.0, 1.0), 2.0) * 3.0;
	float near = mix(0.10, 0.05, hind);
	const float BIT = 0.12;
	vec3 p = out_there(sheet(at, hind, raised), side, swing, MODEL_MATRIX, near);
	vec3 px = out_there(sheet(at + vec2(BIT, 0.0), hind, raised), side, swing, MODEL_MATRIX, near);
	vec3 pz = out_there(sheet(at + vec2(0.0, BIT), hind, raised), side, swing, MODEL_MATRIX, near);
	vec3 n = normalize(cross(pz - p, px - p) * side + vec3(0.0, 1e-6, 0.0));
	v_pos = p;
	v_n = n;
	mat3 back = transpose(mat3(MODEL_MATRIX)) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	VERTEX = back * (p - MODEL_MATRIX[3].xyz);
	NORMAL = normalize(back * n);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	vec4 paint = texture(u_paint, UV);
	vec4 grain = texture(g_noise, UV * vec2(7.0, 14.0));
	float thin = 1.0 - paint.a;
	Skin s;
	s.c = paint.rgb * paint.rgb * (0.94 + 0.12 * grain.r);
	s.ao = COLOR.a;
	s.rough = 0.62;
	s.trans = 0.95 * thin;
	// silk full of light when the moon stands behind it
	float behind = pow(sat(dot(rd, g_sun_dir)), 3.0) * far_sun(v_pos);
	float edge = pow(max(1.0 - abs(dot(n, rd)), 0.0), 3.0);
	vec3 silver = vec3(0.86, 0.94, 1.0);
	s.glow = s.c * thin * g_sun_col * behind * 0.30;
	s.glow += s.c * silver * u_glow * thin * (0.75 + 0.5 * grain.g) * (0.7 + 0.6 * edge);
	// the dust on it: here and there a scale catches the light
	vec2 cell = UV * vec2(1024.0, 2048.0) / 7.0;
	vec2 id = floor(cell);
	vec2 h = hash22(id);
	float dot_ = smoothstep(0.24, 0.10, length(fract(cell) - 0.3 - 0.4 * h)) * step(0.80, h.y) * smoothstep(45.0, 12.0, d);
	float turn = pow(sat(sin(h.x * TAU + dot(n, vec3(9.0, 7.0, 8.0)) + dot(rd, vec3(14.0, 9.0, 11.0)))), 12.0);
	float gold = smoothstep(0.86, 1.0, v_aux.x);
	s.glow += mix(silver, vec3(1.0, 0.80, 0.46), gold) * dot_ * turn * (0.25 + 0.75 * thin) * (luma(sky_light(n)) * 2.4 + luma(g_sun_col) * 0.22);
	MOTH_LIGHT_UP(s, n, 0.42 * thin)
	BASK
}
WBW_LIGHT
