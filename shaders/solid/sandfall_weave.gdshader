// Knotted carpets and saddle rugs of the Sandfall. The pattern is worked out knot by knot from where one is on the rug, so a rug is
// only a plain sheet. UV.x: 0..1 across it; UV.y: along it, in widths; CUSTOM0.y: 0..1 along the whole of it.
// Vertex colour: the ground colour. CUSTOM0: wear (worn thin), y as above, sway, phase (which of the patterns).
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "../lib/air.gdshaderinc"
#include "../lib/light.gdshaderinc"
#include "../lib/rock.gdshaderinc"
#include "../lib/wet.gdshaderinc"
const vec3 INDIGO = vec3(0.022, 0.050, 0.108);
const vec3 MADDER = vec3(0.205, 0.052, 0.034);
const vec3 CREAM = vec3(0.560, 0.460, 0.320);
const vec3 OCHRE = vec3(0.420, 0.225, 0.070);
varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_aux;

void vertex() {
	v_aux = CUSTOM0;
	vec3 p = VERTEX;
	float a = TIME * 1.8 + p.x * 0.4 + p.z * 0.3 - p.y * 1.5;
	p += (vec3(sin(a) + 0.4, 0.0, sin(a * 0.7) * 0.5) * 0.10 + NORMAL * sin(a * 1.7) * 0.03) * v_aux.z * (0.2 + g_weather.x);
	VERTEX = p;
	v_pos = p;
	v_n = NORMAL;
}

/// 0 ground, 1 to 4 the wools, at a knot of the field.
float field(vec2 k, float kind) {
	if (kind < 0.34) {                       // a lattice of stepped diamonds
		vec2 q = abs(mod(k, vec2(16.0, 20.0)) - vec2(8.0, 10.0));
		float r = q.x + floor(q.y * 0.8);
		if (r < 1.5) return 4.0;
		if (r < 3.5) return 3.0;
		if (r < 5.5) return 1.0;
		return r > 7.5 && r < 8.5 ? 3.0 : (q.x > 6.5 && q.y > 8.5 ? 4.0 : 0.0);
	}
	if (kind < 0.67) {                       // great eight-sided flowers down the middle
		vec2 q = abs(mod(k + vec2(0.0, 0.0), vec2(32.0, 30.0)) - vec2(16.0, 15.0));
		float r = max(max(q.x, q.y), (q.x + q.y) * 0.71);
		if (r < 2.5) return 4.0;
		if (r < 5.0) return mod(q.x + q.y, 4.0) < 2.0 ? 3.0 : 1.0;
		if (r < 6.5) return 3.0;
		if (r < 10.5) return min(q.x, q.y) < 1.5 ? 4.0 : (abs(q.x - q.y) < 1.5 ? 3.0 : 1.0);
		if (r < 11.5) return 3.0;
		return q.x > 13.0 && q.y > 12.0 ? 4.0 : 0.0;
	}
	float band = mod(floor(k.y / 7.0), 4.0); // stripes with teeth
	float y = mod(k.y, 7.0);
	float tooth = abs(mod(k.x, 8.0) - 4.0);
	if (band < 0.5) return tooth > y ? 0.0 : 3.0;
	if (band < 1.5) return abs(y - 3.0) < 1.0 ? 3.0 : 1.0;
	if (band < 2.5) return tooth + abs(y - 3.0) < 3.0 ? 4.0 : 0.0;
	return abs(y - 3.0) < 1.0 ? 4.0 : 2.0;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 n = normalize(v_n);
	if (!FRONT_FACING) n = -n;
	vec3 ground = COLOR.rgb * COLOR.rgb;
	const float KNOTS = 64.0;
	vec2 k = floor(vec2(UV.x, UV.y) * KNOTS);
	float along = UV.y / max(v_aux.y, 1e-3);
	float from_end = min(v_aux.y, 1.0 - v_aux.y) * along * KNOTS;
	float rim = floor(min(min(UV.x, 1.0 - UV.x) * KNOTS, from_end));
	float side = min(UV.x, 1.0 - UV.x) * KNOTS < from_end ? k.y : k.x;
	float w = 0.0;
	if (rim < 1.0) w = 2.0;
	else if (rim < 2.0) w = 3.0;
	else if (rim < 7.0) w = abs(mod(side, 8.0) - 4.0) + abs(rim - 4.0) < 2.5 ? 3.0 : (abs(mod(side, 8.0) - 4.0) > 3.5 ? 4.0 : 1.0);
	else if (rim < 8.0) w = 3.0;
	else if (rim < 9.0) w = 2.0;
	else w = field(k, v_aux.w);
	vec3 c = w < 0.5 ? ground : (w < 1.5 ? INDIGO : (w < 2.5 ? MADDER * 0.45 : (w < 3.5 ? CREAM : OCHRE)));
	// from afar the knots run together
	float blur = smoothstep(0.7, 2.2, fwidth(UV.x * KNOTS) + fwidth(UV.y * KNOTS));
	c = mix(c, mix(ground, vec3(0.13, 0.075, 0.06), 0.30), blur * 0.7);
	vec2 f = fract(vec2(UV.x, UV.y) * KNOTS) - 0.5;
	float pile = 1.0 - 0.35 * smoothstep(0.25, 0.5, max(abs(f.x), abs(f.y))) * smoothstep(5.0, 1.5, d);
	float worn = texture(g_noise, UV * 0.9 + v_aux.w).r * 0.6 + texture(g_noise, UV * 3.7).g * 0.4;
	c = mix(c, vec3(0.36, 0.26, 0.17), smoothstep(0.62 - 0.3 * v_aux.x, 0.80, worn) * v_aux.x * 0.45);
	c *= pile * (0.80 + 0.34 * texture(g_noise, vec2(UV.y * 1.7, UV.x * 0.1)).r);
	c = mix(c, vec3(0.42, 0.29, 0.18), 0.02 + 0.08 * v_aux.x);
	float rough = 0.95;
	c = snow_on(c, n, n, p, 0.0, rough);
	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(n);
	v_rad = sky_light(n) * PI * 0.4;
	EMISSION = c * wave_glow(p) + wave_glow(p) * 0.12;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.35;
	BASK
}
WBW_LIGHT
