// The crane's body: small feathers laid like scales, the black of the neck, the bare red crown, horn, and the eye.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "crane.gdshaderinc"

void vertex() {
	v_aux = CUSTOM0;
	v_rest = VERTEX;
	vec3 p = VERTEX, n = NORMAL, t = TANGENT;
	int bone = int(CUSTOM0.x * 255.0 + 0.5);
	if (bone == 0) p += n * (u_air.z * 0.045 * smoothstep(2.0, -0.6, p.z) * smoothstep(0.6, -0.8, p.y) + u_air.y * 0.03);
	on_bones(p, n, t, bone, CUSTOM0.y);
	TO_WORLD(p, n, t)
}

// One coat of scales, each feather's tip towards +x and lying over the next. Returns: along it, across it, how near under the edge of
// the one above, and a number of its own
vec4 coat(vec2 q) {
	float row = floor(q.x);
	float x = q.x - row;
	float y1 = q.y + 0.5 * mod(row - 1.0, 2.0);
	float a = fract(y1) - 0.5;
	float tip = 0.70 * sqrt(max(0.0, 1.0 - 4.0 * a * a * 0.92));
	if (x < tip) return vec4((x + 1.0) / 1.70, a * 2.0, 0.0, hash12(vec2(floor(y1), row - 1.0)));
	float y0 = q.y + 0.5 * mod(row, 2.0);
	return vec4(x / 1.70, (fract(y0) - 0.5) * 2.0, smoothstep(0.30, 0.0, x - tip), hash12(vec2(floor(y0), row)));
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
	s.trans = 0.0;
	s.rough = 0.8;
	float look = v_aux.w * 4.0;
	if (look < 0.4) {
		float small = smoothstep(-3.0, -5.2, v_rest.z);
		float size = small > 0.5 ? 0.13 : 0.40;
		vec2 q = UV / vec2(size * 1.25, size);
		float seen = smoothstep(0.55, 0.12, fwidth(q.y) + fwidth(q.x) * 0.5) * smoothstep(0.5, 0.32, 0.5 - abs(small - 0.5));
		vec4 f = coat(q + (texture(g_noise, UV * 0.35).rg - 0.5) * 0.5);
		float barb = texture(g_noise, vec2(f.x * 0.35 + abs(f.y) * 0.5 + f.w, f.y * 3.1 + f.w * 7.0)).r - 0.5;
		float rim = smoothstep(0.72, 0.98, f.x * (0.86 + 0.14 * f.y * f.y) + 0.10 * f.y * f.y);
		float black = smoothstep(0.30, 0.70, v_aux.z + (f.x - 0.5) * 0.35 * seen + barb * 0.25);
		vec3 white = s.c * (0.94 + 0.10 * (f.w - 0.5) * seen + barb * 0.10 * seen);
		white *= mix(vec3(1.0), vec3(0.80, 0.83, 0.88), f.z * 0.75 * seen);
		white *= 1.0 + 0.06 * rim * seen;
		vec3 dark = vec3(0.020, 0.021, 0.025) * (1.0 + (0.9 * rim + barb * 0.8 - 0.6 * f.z) * seen) + vec3(0.004, 0.006, 0.011) * pow(abs(1.0 - abs(dot(n, rd))), 2.0) * 6.0;
		s.c = mix(white, dark, black);
		s.ao *= 1.0 - 0.28 * f.z * seen;
		n = normalize(n + (t * (0.16 - 0.30 * rim) + bt * f.y * 0.30 + bt * barb * 0.25) * seen * 0.75);
		s.trans = 0.10;
		s.rough = mix(0.82, 0.60, black);
	} else if (look < 1.5) {
		// bare skin, grained like a berry
		vec2 q = v_rest.xz * 26.0;
		vec2 id = floor(q), g = fract(q) - 0.5 - (hash22(id) - 0.5) * 0.3;
		float seen = smoothstep(0.6, 0.15, fwidth(q.x) + fwidth(q.y));
		float bump = smoothstep(0.5, 0.1, length(g)) * seen;
		s.c *= 0.80 + 0.35 * bump + 0.25 * (texture(g_noise, v_rest.xz * 1.9).r - 0.5);
		n = normalize(n - (t * g.y + bt * g.x) * 0.7 * seen);
		s.rough = 0.62;
	} else if (look < 2.5) {
		float ring = abs(fract(UV.x / 0.125 + 0.10 * sin(UV.y * 30.0)) - 0.5) * 2.0;
		float seen = smoothstep(0.5, 0.15, fwidth(UV.x) / 0.125) * step(-7.0, v_rest.z);
		float grain = texture(g_noise, UV * vec2(0.7, 2.6)).r;
		s.c *= 0.72 + 0.55 * grain;
		s.c *= 1.0 - 0.45 * seen * smoothstep(0.80, 0.98, ring);
		n = normalize(n + t * (smoothstep(0.75, 1.0, ring) - 0.2) * 0.35 * seen);
		s.rough = v_rest.z < -7.0 ? 0.42 : 0.55;
	} else {
		float r = length(UV);
		float iris = smoothstep(0.80, 0.74, r);
		vec3 ring = mix(vec3(0.20, 0.075, 0.022), vec3(0.42, 0.20, 0.06), smoothstep(0.42, 0.72, r)) * (0.75 + 0.5 * texture(g_noise, vec2(atan(UV.y, UV.x) * 1.2, r * 0.3)).r);
		s.c = mix(vec3(0.012), ring, iris);
		s.c = mix(vec3(0.004), s.c, smoothstep(0.46, 0.52, r));
		s.rough = 0.07;
		s.c += vec3(0.55) * smoothstep(0.17, 0.10, length(UV - vec2(-0.26, 0.34))) * u_face.y;
		// lids meet a little below the middle
		float edge = 0.10 * UV.x * UV.x;
		float shut = max(smoothstep(-0.03, 0.03, UV.y - mix(0.80, -0.22, u_face.x) + edge), smoothstep(0.03, -0.03, UV.y - mix(-0.86, -0.20, u_face.x) - edge));
		s.c = mix(s.c, vec3(0.050, 0.050, 0.054), shut);
		s.rough = mix(s.rough, 0.7, shut);
	}
	CRANE_LIGHT_UP(s, n)
	BASK
}
WBW_LIGHT
