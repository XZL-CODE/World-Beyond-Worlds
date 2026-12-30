// The body of the ink dragon: contour, scales as single dabs, wash. Drawn the same way on the rock and in the air.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "dragon.gdshaderinc"

void vertex() {
	v_aux = CUSTOM0;
	v_rest = VERTEX;
	vec3 p = VERTEX, n = NORMAL, t = TANGENT;
	int joint = int(v_aux.w * 8.0 + 0.5);
	float z0 = p.z;
	if (joint == 1) open_jaw(p, n, v_aux.z);
	else if (joint > 1) {
		walk(p, n, t, v_aux.z, joint - 2);
		z0 = joint < 4 ? HIP_A.z : HIP_B.z;
		p.z += z0;
	} else if (v_aux.y > 0.70) p.x += sin(u_flow.x * 1.3 - p.z * 0.5) * 0.16 * v_aux.z;
	if (joint == 0) z0 = p.z;
	v_flat = hang(p, n, t, z0);
	VERTEX = p; NORMAL = n; TANGENT = t;
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	v_t = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);
	POSITION = on_rock(PROJECTION_MATRIX, VIEW_MATRIX, v_pos, CAMERA_POSITION_WORLD, v_flat);
}

// scales like tiles, free ends towards the tail. x: ink, y: how high it stands, zw: the slope
vec4 scales(vec2 q, float torn) {
	const float ROW = 0.56, R = 0.66;
	float first = ceil((q.x - R) / ROW);
	for (int k = 0; k < 3; k++) {
		float r = first + float(k);
		float odd = 0.5 * mod(r, 2.0);
		vec2 c = vec2(r * ROW, floor(q.y - odd) + 0.5 + odd);
		vec2 d = q - c;
		float e = length(d) / R;
		if (e < 1.0 || k == 2) {
			float own = hash12(c * 7.0 + 3.0);
			float rim = smoothstep(0.76 + 0.10 * torn, 0.92, e) * (0.55 + 0.45 * smoothstep(-0.3, 0.5, d.x / R)) * (0.70 + 0.3 * own);
			float root = smoothstep(0.30, -0.75, d.x / R) * (0.30 + 0.55 * own);
			float dab = smoothstep(0.30, 0.05, length(d * vec2(0.55, 1.2) + vec2(0.06, 0.0))) * 0.30 * step(0.45, own);
			return vec4(max(rim, max(root, dab)), 1.0 - e, d / R);
		}
	}
	return vec4(0.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 out_of_rock = normalize((MODEL_MATRIX * vec4(u_rock, 0.0)).xyz);
	vec3 seen = normalize(mix(-rd, out_of_rock, v_flat));
	vec3 n = normalize(v_n);
	if (dot(n, seen) < 0.0) n = -n;
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	int look = int(v_aux.y * 8.0 + 0.5);
	float open = COLOR.a;
	float turn = dot(n, seen);
	vec3 q = v_rest;
	vec4 big = texture(g_noise, vec2(q.z * 0.031, UV.y * 0.7 + q.y * 0.05));
	vec4 fine = texture(g_noise, vec2(q.z * 0.29, UV.y * 1.9) + (look == 0 ? vec2(0.0) : q.xy * 0.23));
	float bristle = texture(g_noise, vec2(q.z * 0.07 + q.x * 0.05, UV.y * 5.0 + q.y * 0.9)).g;
	float around = abs(UV.y);
	float tone = 0.0;
	float bare = 1.0;
	float rough = 0.86;
	vec3 tint = vec3(0.0);
	vec3 lie = n;

	if (look == 0 || (look == 5 && v_aux.z < 0.72)) {
		vec2 s = look == 0 ? vec2(UV.x, UV.y * 0.5) * 24.0 : vec2(UV.x * 3.4, UV.y * 5.0);
		float thin = max(fwidth(s.x), fwidth(s.y));
		float clear = smoothstep(0.62, 0.20, thin);
		vec4 k = scales(s, fine.r);
		float back = look == 0 ? smoothstep(0.26, 0.92, around) : 0.45 + 0.4 * v_aux.z;
		float pool = smoothstep(0.36, 0.72, big.r * 0.65 + fine.g * 0.35);
		float wash = 0.10 + 0.46 * back + 0.42 * (pool - 0.45);
		tone = mix(wash + 0.12, wash * 0.72 + k.x * (0.42 + 0.45 * back + 0.25 * pool), clear);
		lie = normalize(n + (t * k.z + bt * k.w) * 0.34 * clear * (1.0 - v_flat));
		if (look == 0) {
			// plates under the belly, each closed with one stroke
			float plate = smoothstep(0.285, 0.262, around);
			float w = fract(UV.x * 24.0 / 1.7);
			float soft = smoothstep(0.9, 0.3, fwidth(UV.x * 14.0));
			float stroke = smoothstep(0.80 + 0.12 * bristle, 0.97, w);
			float edge = smoothstep(0.022, 0.0, abs(around - 0.272));
			tone = mix(tone, 0.04 + 0.30 * smoothstep(0.55, 0.0, w) * soft * fine.b * 1.6 + 0.80 * max(stroke * soft, edge * 0.8), plate);
			bare = mix(1.0, 1.12, plate);
		}
	} else if (look == 2) {
		// two circles that wait for their dots
		bool left = q.x < 0.0;
		float done = left ? u_head.w : u_head.z;
		vec3 at = normalize(q - vec3(left ? -0.90 : 0.90, 0.62, -2.74));
		vec3 rest_on = normalize(vec3(left ? -0.80 : 0.80, 0.10, -0.62));
		float a = acos(clamp(dot(at, normalize(mix(rest_on, u_gaze, 0.38 * done))), -1.0, 1.0));
		tone = 0.02 + 0.9 * smoothstep(0.98, 1.16, a + 0.08 * bristle);
		bare = 1.25;
		float red = smoothstep(0.74, 0.62, a / max(done, 0.01) + 0.10 * (bristle - 0.5)) * step(0.01, done);
		float hole = smoothstep(0.36, 0.30, a / max(done * done, 0.01));
		tint = vec3(0.62, 0.050, 0.018) * red * (1.0 - hole) * (0.75 + 0.5 * bristle);
		tone = mix(tone, 1.0, max(hole, 0.9 * smoothstep(0.10, 0.0, abs(a - 0.72)) * done));
		float glint = smoothstep(0.13, 0.08, distance(at, normalize(rest_on + vec3(0.0, 0.34, -0.16)))) * done;
		tone *= 1.0 - glint;
		red *= 1.0 - glint;
		if ((at.y + 0.25 * at.z * at.z) > 1.15 - 2.2 * u_head.y) { tone = 0.72; tint = vec3(0.0); red = 0.0; }
		rough = mix(0.8, 0.16, done);
		bare *= 1.0 - red;
		open = mix(open, 1.0, 0.6);
	} else if (look == 3) {
		tone = v_aux.x * 0.85 + 0.25 * (bristle - 0.45);
		bare = 1.12;
	} else if (look == 4) {
		tone = 0.50 + 0.3 * fine.r;
		tint = vec3(0.035, 0.010, 0.008);
		rough = 0.5;
	} else if (look == 6) {
		tone = v_aux.x * 1.05 + 0.35 * (bristle - 0.4);
		if (UV.y > 0.45 && texture(g_noise, vec2(UV.x * 0.55 + q.z * 0.13, UV.y * 0.10)).r < UV.y * 0.62) discard;
	} else {
		// the face and the hands: wash in the hollows, hatched with a dry brush
		float hollow = smoothstep(0.92, 0.45, open);
		float dry = smoothstep(0.50, 0.66, bristle * 0.6 + fine.r * 0.4 + v_aux.x * 0.16 - 0.08);
		tone = v_aux.x * 0.42 + hollow * 0.62 + dry * 0.34 + 0.12 * (big.g - 0.5);
	}

	// the contour: one loaded stroke, breaking where the brush ran dry
	if (look != 2) {
		float press = 0.30 + 0.16 * big.b + 0.10 * (bristle - 0.5);
		float stroke = smoothstep(press + 0.10, press - 0.06, turn);
		tone = max(tone, stroke * (0.80 + 0.2 * fine.r) * step(0.13, bristle + 0.12));
		tone += 0.30 * smoothstep(0.80, 0.42, open);
	}
	// from the eyes ink runs through all of it; what it has reached is dark and wet
	float along = q.z + 7.5;
	float ring = exp(-pow(abs((along - u_ink.x + 1.8 * (fine.r - 0.5)) / 2.2), 2.0)) * u_ink.y;
	float wet = u_ink.z;
	tone = clamp(tone, 0.0, 1.0);
	tone = mix(tone * 0.80, pow(max(tone, 0.0), 0.72), wet) + ring * 0.75;
	if (u_ghost > 0.5) {
		tone = 0.06 + 0.34 * smoothstep(0.40, 0.10, turn) * bristle;
		tint = vec3(0.0);
		bare = 0.92;
		if (fine.g * 0.6 + bristle * 0.4 < 0.40) discard;
	}
	if (missing(tone, v_rest, v_pos, UV.y, v_flat)) discard;
	vec3 c = washed(tone, bare * (0.86 + 0.24 * fine.b)) + tint;
	rough = mix(rough, 0.42, wet * smoothstep(0.45, 0.95, tone) * (1.0 - v_flat) * step(0.6, rough));
	lie = normalize(mix(lie, out_of_rock, v_flat));
	open = mix(open, 1.0, v_flat * 0.8);
	DRAGON_LIGHT_UP(c, lie, rough, open)
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
