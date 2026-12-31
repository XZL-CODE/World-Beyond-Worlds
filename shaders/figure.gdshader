shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
// One person, everything they wear and carry, in one surface (see core/player/figure_mesh.gd).
// CUSTOM0: kind, roughness, pattern, phase. UV in metres round and along each part.
#include "figure.gdshaderinc"
uniform int u_pattern = 0;            // 0 plain 1 stripe 2 check 3 dots 4 waves
uniform vec3 u_ink = vec3(0.3);       // the pattern's colour
instance uniform float i_lit = 1.0;   // the lantern's flame
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying flat vec4 v_k;

void vertex() {
	v_k = CUSTOM0;
	v_pos = VERTEX;
	v_n = NORMAL;
	v_t = TANGENT;
}

float pattern(vec2 uv, float d) {
	vec2 q = uv * 14.0;
	float w = fwidth(q.x) + fwidth(q.y) + 0.02;
	float k = 0.0;
	if (u_pattern == 1) k = smoothstep(0.30 + w, 0.30 - w, abs(fract(q.x * 0.8) - 0.5) * 2.0);
	else if (u_pattern == 2) k = 0.5 * step(0.5, fract(q.x * 0.6)) + 0.5 * step(0.5, fract(q.y * 0.6));
	else if (u_pattern == 3) {
		q *= 0.75;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		k = smoothstep(0.24 + w, 0.24 - w, length(fract(q) - 0.5));
	} else if (u_pattern == 4) {
		q *= 0.6;
		k = smoothstep(0.2 + w, 0.2 - w, abs(fract(q.y + 0.22 * abs(sin(q.x * 2.2))) - 0.5) * 2.0);
	}
	return k * smoothstep(1.2, 0.3, w);
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	float ao = COLOR.a;
	if (!FRONT_FACING) {
		n = -n;
		ao *= 0.55;
	}
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	vec3 c = COLOR.rgb * COLOR.rgb;
	int kind = int(v_k.x + 0.5);
	float rough = v_k.y;
	float metal = 0.0;
	float trans = 0.0;
	vec3 glow = vec3(0.0);
	vec2 uv = UV + v_k.w * vec2(3.7, 1.9);
	float near = smoothstep(9.0, 2.0, d);
	float soft = texture(g_noise, uv * vec2(0.9, 0.5)).r;
	if (kind == 0) {
		// indigo-dyed cotton: threads up close, uneven dye, wear on the folds
		if (v_k.z > 0.0) c = mix(c, u_ink, pattern(UV, d) * 0.62);
		vec4 th = texture(g_noise, uv * vec2(7.0, 11.0));
		c *= 0.78 + 0.36 * soft + 0.24 * (th.r - 0.5) * near;
		n = normalize(n + (t * (th.g - 0.5) + bt * (th.b - 0.5)) * 0.35 * near + (t * (soft - 0.5)) * 0.25);
		trans = 0.18;
	} else if (kind == 1) {
		// plaited straw: strands across, darker where they cross
		float over = mod(floor(UV.y * 62.0), 2.0) * PI;
		float a = sin(UV.x * 230.0 + over);
		float row = abs(fract(UV.y * 62.0) - 0.5) * 2.0;
		float far_k = smoothstep(2.0, 0.5, max(fwidth(UV.x) * 230.0, fwidth(UV.y) * 124.0));
		float streak = texture(g_noise, vec2(UV.x * 2.6, UV.y * 0.25) + v_k.w).r;
		c *= (0.62 + 0.34 * soft + 0.42 * streak) * mix(1.0, (0.90 + 0.18 * a) * (1.0 - 0.30 * smoothstep(0.7, 1.0, row)), far_k);
		n = normalize(n + (t * cos(UV.x * 230.0 + over) * 0.20 + bt * (row - 0.5) * 0.15) * far_k);
		trans = 0.25;
	} else if (kind == 2) {
		float fibre = texture(g_noise, uv * vec2(2.3, 6.0)).r;
		c *= 0.90 + 0.18 * fibre;
		trans = 0.12;
	} else if (kind == 3) {
		c *= 0.80 + 0.36 * texture(g_noise, uv * vec2(6.0, 0.8)).r;
	} else if (kind == 4) {
		float on = i_lit * (0.93 + 0.07 * sin(TIME * 7.0 + p.x) * sin(TIME * 4.3)) * mix(0.45, 1.0, g_lamps);
		float core = pow(abs(dot(n, rd)), 1.4);
		glow = c * vec3(3.2, 1.55, 0.56) * on * (0.35 + 0.85 * core);
		trans = 0.6;
	} else if (kind == 5) {
		float strand = texture(g_noise, uv * vec2(9.0, 0.7)).r;
		c *= 0.65 + 0.8 * strand;
		n = normalize(n + t * (strand - 0.5) * 0.5 * near);
	} else {
		metal = 1.0;
	}
	float wet = max(g_weather.y * 0.4, smoothstep(0.25, -0.05, p.y - g_sky.w) * g_rock_mix.z);
	c *= 1.0 - 0.4 * wet;
	rough = mix(rough, 0.35, wet * 0.7);
	c = snow_on(c, n, normalize(v_n), p, -0.42, rough);
	float hush = hush_at(p.xz) * 0.8;
	c = mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), hush);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	v_irr = sky_light(n) * roofed(p);
	vec3 r = reflect(rd, n);
	vec3 env = rough > 0.6 ? sky_light(r) * PI * 0.55 : mix(g_amb_down * 0.3, sky_seen(r, rough), smoothstep(-0.3, 0.15, r.y));
	v_rad = env * roofed(p);
	vec3 em = glow;
	if (kind == 0 || kind == 5) em += fuzz(c, n, rd) * ao * roofed(p);
	em += c * (wave_glow(p) + water_light(p, n) * ao / PI);
	EMISSION = em;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p) * under_light(p);
	v_trans = trans;
	BASK
}
WBW_LIGHT
