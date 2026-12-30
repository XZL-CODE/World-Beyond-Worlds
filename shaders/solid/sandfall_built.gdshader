// What people built in the Sandfall out of the ground itself. The material says in u_kind which of the two it is (core/mats.gd):
//   0  rammed earth, lift upon lift, with straw in it    1  rose sandstone, cut: every block keeps the layers of its own bed
// Vertex colour as in lib/solid.gdshaderinc. CUSTOM0: wear = how clearly the joints or lifts show (earth with little of it is smooth plaster), sway = how clean it is swept
// of blown sand, and from 0.8 on trodden smooth (nothing here moves), phase = sets copies apart.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
#include "../lib/wet.gdshaderinc"
#include "../lib/land.gdshaderinc"
#include "../sandfall_stone.gdshaderinc"
instance uniform vec4 i_tint : source_color = vec4(1.0);
uniform int u_kind = 0;

varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_t;
varying vec4 v_aux;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_t = TANGENT;
	v_aux = CUSTOM0;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 face = normalize(v_n);
	vec3 n = face;
	vec3 t = normalize(v_t);
	vec3 bt = cross(n, t);
	vec3 c = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	float ao = COLOR.a;
	float wear = v_aux.x;
	vec2 uv = UV + v_aux.w * vec2(3.7, 1.9);
	float near = smoothstep(50.0, 10.0, d);
	float cav = 0.6;

	if (u_kind == 1) {
		vec2 b = uv * vec2(0.95, 1.75);
		b.x += 0.5 * mod(floor(b.y), 2.0) + 0.2 * hash12(vec2(floor(b.y), 3.0));
		float own = mix(0.5, hash12(floor(b) + 7.0), step(0.02, wear));
		float bed = uv.y + 0.05 * texture(g_noise, uv * 0.21 + own).g + own * 9.0;
		float thick = texture(g_noise, vec2(bed * 0.16, own * 0.7 + 0.31)).r;
		float fine = texture(g_noise, vec2(bed * 1.15 + uv.x * 0.012, own + 0.13)).r;
		c *= mix(vec3(0.76, 0.64, 0.60), vec3(1.16, 1.12, 1.06), mix(smoothstep(0.32, 0.66, thick * 0.65 + fine * 0.35), 0.8, 0.7 * smoothstep(0.75, 0.95, v_aux.z)));
		vec4 k = texture(g_rock, uv * 0.40);
		vec4 k2 = texture(g_rock, uv * 1.6 + 0.31);
		cav = k.g * 0.5 + k2.g * 0.5;
		float trodden = smoothstep(0.75, 0.95, v_aux.z);          // feet have polished it: a shadow falls on it whole
		c *= mix((0.66 + 0.5 * k.r) * (0.66 + 0.55 * k2.g), 0.86 + 0.16 * k.r, trodden);
		n = normalize(n + (t * (k.b * 2.0 - 1.0 + k2.b - 0.5) + bt * (k.a * 2.0 - 1.0 + k2.a - 0.5 - (fine - 0.5) * 0.9)) * mix(0.62, 0.12, trodden) * near);
		if (wear > 0.02) {
			vec2 f = abs(fract(b) - 0.5);
			float soft = clamp(fwidth(b.y) * 1.5, 0.02, 0.3);
			float bite = (k2.r - 0.5) * 0.05;
			float joint = smoothstep(0.5, 0.455 - soft, max(f.x * 1.03, f.y) + bite);
			c *= mix(1.0, (0.84 + 0.30 * own) * mix(0.40, 1.0, joint), wear * smoothstep(1.2, 0.3, fwidth(b.y)));
		}
	} else {
		float lift = uv.y / 0.17 + 0.35 * texture(g_noise, vec2(uv.x * 0.05, uv.y * 0.02)).r;
		float row = floor(lift);
		float edge = abs(fract(lift) - 0.5);
		float own = hash12(vec2(row, 3.0));
		float show = wear * smoothstep(1.0, 0.25, fwidth(lift));
		c *= mix(vec3(1.0), mix(vec3(0.86, 0.80, 0.76), vec3(1.08, 1.05, 1.0), own), 0.35 + 0.65 * show);
		c *= 1.0 - 0.42 * show * smoothstep(0.38, 0.5, edge + (texture(g_noise, uv * 0.9).b - 0.5) * 0.22);
		float clod = texture(g_noise, uv * vec2(1.1, 1.6)).r;
		float straw = texture(g_noise, vec2(uv.x * 2.1 + uv.y * 0.9, uv.y * 13.0 - uv.x * 3.0)).b;
		vec4 k = texture(g_rock, uv * 0.55);
		float raw = mix(0.18, 1.0, smoothstep(0.15, 0.8, wear));  // a lived-in wall is plastered every autumn, a ruin never again
		cav = mix(0.75, k.g, raw);
		c *= (0.70 + 0.42 * clod) * mix(1.0, 0.76 + 0.36 * k.g, raw);
		c = mix(c, c * 1.35 + 0.03, smoothstep(0.66, 0.80, straw) * 0.5 * near);
		n = normalize(n + (t * (k.b * 2.0 - 1.0) + bt * (k.a * 2.0 - 1.0)) * 0.42 * raw * near);
		// rain is rare, and remembered: dark runs below the edges
		float run = texture(g_noise, vec2(dot(p.xz, vec2(t.x, t.z)) * 0.8 + v_aux.w, p.y * 0.05)).r;
		c = mix(c, c * vec3(0.66, 0.60, 0.56), smoothstep(0.52, 0.76, run) * 0.5 * (1.0 - abs(face.y)));
	}
	// blown sand lies on every ledge and against every foot
	float land = land_y(p.xz);
	float grain = texture(g_noise, p.xz * 0.43).g;
	float lies = smoothstep(0.62, 0.92, face.y + (0.5 - cav) * 0.5 + (grain - 0.5) * 0.5) * 0.7;
	lies = max(lies, 0.85 * smoothstep(0.55, 0.0, p.y - land + (grain - 0.5) * 0.9) * smoothstep(-0.3, 0.5, face.y));
	lies *= 1.0 - v_aux.z;
	c = mix(c, redder(mix(g_sand_a, g_sand_b, grain), p.xz) * 0.94, lies);
	n = normalize(mix(n, face, lies * 0.7));
	float rough = 0.92;
	float wet = g_weather.y * 0.6;
	c *= 1.0 - 0.4 * wet;
	c = snow_on(c, n, face, p, 0.0, rough);
	ao = ao / (1.0 - 0.55 * luma(c) * (1.0 - ao));
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = mix(rough, 0.35, wet);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = ao * mix(0.62 + 0.45 * cav, 1.0, lies);
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	v_rad = sky_light(n) * PI * 0.4;
	EMISSION = c * wave_glow(p) + wave_glow(p) * 0.12 + wall_light_on(c, p, land) * ao;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
