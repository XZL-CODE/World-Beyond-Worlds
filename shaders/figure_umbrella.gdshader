shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, ambient_light_disabled, specular_disabled;
// The oil-paper umbrella: one mesh that folds and opens (see core/player/figure_umbrella.gd).
// CUSTOM0: part (0 paper, 1 rib, 2 strut, 3 stick), rib number, off the rib sideways, off the rib outwards. UV: round (in ribs), along.
#include "figure.gdshaderinc"
uniform float u_open = 0.0;
uniform float u_ribs = 14.0;
uniform vec3 u_size = vec3(0.62, 0.76, 0.034);   // rib length, height of the crown on the stick, thickness when rolled
uniform vec3 u_color : source_color = vec3(0.78, 0.2, 0.12);
uniform vec3 u_ring : source_color = vec3(0.90, 0.84, 0.70);
varying vec3 v_pos;
varying vec3 v_n;
varying flat vec4 v_k;

// a point of the paper: u counted in ribs, v from the crown to the rim
vec3 paper(float u, float v) {
	float o = u_open;
	float a = u / u_ribs * 2.0 * PI;
	float lean = mix(0.035, 1.02, o) + 0.42 * v * o;
	float reach = u_size.x * (1.0 + 0.24 * o);
	float r = sin(lean) * v * reach;
	float y = u_size.y - cos(lean) * v * reach;
	float f = abs(fract(u) - 0.5) * 2.0;       // 1 on a rib, 0 between two
	float between = 1.0 - f * f;
	r *= 1.0 - between * mix(0.0, 0.045, o) * v;
	y -= between * 0.022 * v * o;
	// rolled up, the paper lies in pleats between the ribs
	r += (1.0 - o) * u_size.z * smoothstep(0.0, 0.12, v) * (0.55 + 0.45 * v) * (1.0 - 0.45 * between);
	return vec3(sin(a) * r, y, -cos(a) * r);
}

void vertex() {
	v_k = CUSTOM0;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (v_k.x < 0.5) {
		const float e = 0.02;
		p = paper(UV.x, UV.y);
		vec3 du = paper(UV.x + e, max(UV.y, 0.02)) - paper(UV.x - e, max(UV.y, 0.02));
		vec3 dv = paper(UV.x, UV.y + e) - paper(UV.x, UV.y - e);
		n = normalize(cross(dv, du) + vec3(0.0, 1e-7, 0.0));
	} else if (v_k.x < 2.5) {
		float a = v_k.y / u_ribs * 2.0 * PI;
		vec3 out_ = vec3(sin(a), 0.0, -cos(a));
		vec3 side = vec3(cos(a), 0.0, sin(a));
		vec3 q = paper(v_k.y, UV.y);
		if (v_k.x > 1.5) q = mix(vec3(0.0, u_size.y - mix(0.44, 0.26, u_open), 0.0) + out_ * 0.012, paper(v_k.y, 0.55), UV.y);
		p = q + side * v_k.z + vec3(0.0, v_k.w, 0.0) - out_ * 0.004;
		n = normalize(side * v_k.z + vec3(0.0, v_k.w, 0.0) + 1e-5);
	}
	vec4 w = MODEL_MATRIX * vec4(p, 1.0);
	v_pos = w.xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * n);
	VERTEX = (VIEW_MATRIX * w).xyz;
	NORMAL = (VIEW_MATRIX * vec4(v_n, 0.0)).xyz;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	vec3 c = COLOR.rgb * COLOR.rgb;
	float rough = 0.7;
	float trans = 0.0;
	float ao = 1.0;
	if (v_k.x < 0.5) {
		float v = UV.y;
		float w = fwidth(v) + 0.004;
		float ring = smoothstep(0.47 - w, 0.47 + w, v) * smoothstep(0.64 + w, 0.64 - w, v);
		c = mix(u_color, u_ring, ring);
		c = mix(c, vec3(0.035, 0.028, 0.025), smoothstep(0.10 + w, 0.10 - w, v));
		c = mix(c, c * 0.45, smoothstep(0.965 - w, 0.965 + w, v));
		float f = abs(fract(UV.x) - 0.5) * 2.0;
		float rib = smoothstep(1.0 - 0.028 / max(v, 0.06), 1.0 - 0.012 / max(v, 0.06), f);
		c *= mix(1.0, 0.62, rib);
		c *= 0.80 + 0.36 * texture(g_noise, vec2(UV.x * 0.31, v * 0.9)).r;
		ao = mix(0.55 + 0.45 * f, 1.0, u_open);
		rough = 0.45;
		trans = 1.0;
	}
	float hush = hush_at(p.xz) * 0.35;
	c = mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), hush);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	// light soaks through oiled paper: the shaded side glows with what falls on the other
	v_irr = sky_light(n) + sky_light(-n) * trans * 0.45;
	v_rad = sky_light(reflect(rd, n)) * PI * 0.6;
	EMISSION = c * wave_glow(p);
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = trans;
	BASK
}
WBW_LIGHT
