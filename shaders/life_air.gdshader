// What the air carries round the traveller: rain, snow, sand, ash, petals, leaves, pollen. A cloud of small squares that belongs to
// the world and repeats round the camera, so walking through it feels like walking through it. UV -1..1 over each square.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "life.gdshaderinc"
uniform int u_kind = 0;                 // 0 rain 1 snow 2 sand 3 ash 4 petal 5 leaf 6 pollen
uniform vec3 u_box = vec3(26.0, 14.0, 26.0);
uniform vec3 u_fall = vec3(0.0, -9.0, 0.0);   // metres a second
uniform float u_wind = 1.0;             // how far the wind carries it, metres a second at full wind
uniform float u_stir = 0.0;             // how much it wanders, metres
uniform vec2 u_grain = vec2(0.02, 0.05);      // size from, to
uniform float u_low = 0.0;              // 1: it runs over the ground instead of filling the air
uniform float u_gone = 0.0;             // metres it has been carried so far, summed up by core/life.gd
varying float v_a;
varying float v_face;
varying flat float v_seed;

mat3 turn(vec3 a, float w) {
	float c = cos(w), s = sin(w), k = 1.0 - c;
	return mat3(vec3(a.x * a.x * k + c, a.x * a.y * k + a.z * s, a.x * a.z * k - a.y * s),
		vec3(a.x * a.y * k - a.z * s, a.y * a.y * k + c, a.y * a.z * k + a.x * s),
		vec3(a.x * a.z * k + a.y * s, a.y * a.z * k - a.x * s, a.z * a.z * k + c));
}

void vertex() {
	float i = float(VERTEX_ID / 4);
	vec2 h = hash22(vec2(i, 11.0)), h2 = hash22(vec2(i, 23.0));
	v_seed = h2.x;
	float t = g_time;
	vec3 blow = normalize(vec3(0.92, 0.0, 0.39));
	vec3 v = u_fall * (0.75 + 0.5 * h2.y) + blow * u_wind * g_weather.x;
	vec3 p = vec3(h.x, h2.x, h.y) * u_box + u_fall * (0.75 + 0.5 * h2.y) * t + blow * u_gone * (0.75 + 0.5 * h2.y);
	float w = h.x * 40.0;
	p += u_stir * vec3(sin(t * 0.9 + w) + 0.4 * sin(t * 2.3 + w * 2.0), 0.35 * sin(t * 1.3 + w * 1.7), cos(t * 0.8 + w * 1.3));
	vec3 mid = g_eye + (u_low > 0.5 ? vec3(0.0) : -INV_VIEW_MATRIX[2].xyz * u_box.z * 0.28);
	vec3 q = fract((p - mid) / u_box + 0.5) - 0.5;
	p = mid + q * u_box;
	float ground = land_y(p.xz);
	float skim = 1.0;
	if (u_low > 0.5) {
		p.y = max(ground, g_sky.w) + 0.03 + u_box.y * h2.x * h2.x * h2.x;
		skim = smoothstep(-0.2, 0.4, ground - g_sky.w);
	}
	float d = distance(p, g_eye);
	vec3 e = abs(q);
	float k = is_out(fract(h2.y * 7.13)) * smoothstep(0.5, 0.40, max(e.x, max(e.z, u_low > 0.5 ? 0.0 : e.y))) * step(max(ground, g_sky.w) - 0.02, p.y) * skim;
	float s = mix(u_grain.x, u_grain.y, h.y * h.y) * u_size;
	vec3 n = INV_VIEW_MATRIX[2].xyz;
	vec3 o;
	if (u_kind == 0 || u_kind == 2) {
		vec3 along = normalize(v);
		vec3 side = normalize(cross(along, normalize(g_eye - p)) + vec3(1e-4));
		float wide = max(s, d * 0.0009);
		o = side * UV.x * wide + along * UV.y * (u_kind == 0 ? 0.30 : 0.16) * (0.6 + 0.8 * h.y);
		k *= s / wide;
	} else if (u_kind == 4 || u_kind == 5) {
		vec3 axis = normalize(vec3(h, h2.y) - 0.5);
		mat3 m = turn(axis, w + t * (1.2 + 2.0 * h2.x) + sin(t * 1.7 + w) * 0.8);
		o = m * vec3(UV, 0.0) * s;
		n = m * vec3(0.0, 0.0, 1.0);
	} else {
		o = (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * max(s, d * 0.0011);
		k *= min(1.0, s / (d * 0.0011));
	}
	v_a = k * smoothstep(0.35, 1.2, d);
	v_face = abs(n.y);
	v_pos = p + (v_a > 0.004 ? o : vec3(0.0));
	VERTEX = v_pos;
	NORMAL = n;
}

void fragment() {
	vec2 q = UV;
	float r = length(q);
	float a;
	vec3 c = u_tint.rgb;
	float open = 0.35 + 0.65 * v_face;
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float into = sat(dot(rd, g_sun_dir));
	if (u_kind == 0) a = smoothstep(1.0, 0.2, abs(q.x)) * smoothstep(1.0, 0.3, abs(q.y)) * 0.34;
	else if (u_kind == 1) a = smoothstep(1.0, 0.25, r) * 0.95;
	else if (u_kind == 2) a = smoothstep(1.0, 0.2, abs(q.x)) * smoothstep(1.0, 0.0, abs(q.y)) * 0.55;
	else if (u_kind == 3) { a = smoothstep(1.0, 0.7, r + (texture(g_noise, q * 0.2 + v_seed).r - 0.5) * 1.4); c *= 0.6 + 0.8 * v_seed; }
	else if (u_kind == 4) {
		float w = 0.62 * sqrt(max(1.0 - q.y * q.y, 0.0)) * (0.75 + 0.35 * q.y) - 0.13 * smoothstep(0.55, 1.0, q.y) * (1.0 - smoothstep(0.0, 0.25, abs(q.x)));
		a = smoothstep(0.0, 0.08, w - abs(q.x));
		c *= 0.84 + 0.22 * q.y;
	} else if (u_kind == 5) {
		float w = 0.44 * pow(max(1.0 - q.y * q.y, 0.0), 0.8) * (1.0 - 0.3 * q.y);
		a = smoothstep(0.0, 0.07, w - abs(q.x));
		c *= mix(0.62, 1.0, smoothstep(0.0, 0.06, abs(q.x))) * (0.7 + 0.6 * v_seed);
	} else {
		// pollen is only seen against the light
		a = exp(-r * r * 5.0) * (0.10 + 0.9 * pow(max(into, 0.0), 5.0)) * smoothstep(1.0, 0.8, r) * 0.8;
	}
	a = sat(a * v_a);
	float lit = far_sun(v_pos);
	vec3 light = sky_light(vec3(0.0, open, 0.0)) + g_sun_col / PI * lit * (0.35 + 0.45 * v_face + 0.5 * pow(max(into, 0.0), 4.0));
	if (u_kind == 0) light = sky_light(vec3(0.0, 1.0, 0.0)) * 1.25 + g_sun_col / PI * 0.25;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	float hush = hush_at(v_pos.xz);
	c = mix(c, vec3(luma(c)), hush);
	ALBEDO = mix(c * light, air.rgb, air.a) * a + c * u_glow * a;
	ALPHA = a;
	PREMUL_ALPHA_FACTOR = 1.0;
}
