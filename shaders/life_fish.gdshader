// Fish: small ones in shoals that turn together, koi that idle by themselves. They keep to water of the right depth.
// Own numbers: which shoal, place in it (two), chance.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "life.gdshaderinc"

uniform float u_cell = 70.0;
uniform vec4 u_depth = vec4(-16.0, -9.0, -2.2, -1.2);   // the sea bed here, from too deep to too shallow
uniform vec3 u_shoal = vec3(1.7, 5.0, 0.9);              // how wide a shoal is, how wide it goes round, metres a second
uniform float u_koi = 0.0;
uniform float u_level = -1000.0;                         // of the water, if it is not the sea

vec3 way(vec2 c, vec4 own, float shoal, float t) {
	float a = t * u_shoal.z / u_shoal.y * (shoal < 0.5 ? -1.0 : 1.0) + shoal * 40.0;
	vec2 p = c + vec2(cos(a), sin(a * 0.8 + shoal * 9.0)) * u_shoal.y + vec2(sin(a * 2.3), cos(a * 1.7)) * u_shoal.y * 0.3;
	float w = own.w * 40.0;
	p += (own.yz - 0.5) * 2.0 * u_shoal.x + 0.25 * u_shoal.x * vec2(sin(t * 0.7 + w), cos(t * 0.6 + w * 1.3));
	return vec3(p.x, 0.0, p.y);
}

void vertex() {
	LIFE_START
	float shoal = own.x;
	vec3 h = near_home(hash22(vec2(shoal * 91.7, 3.0)), u_cell);
	float top = u_level > -900.0 ? u_level : g_sky.w;
	float bed = land_y(h.xz) - top;
	float k = is_out(u_koi > 0.5 ? own.w : shoal) * h.y * smoothstep(u_depth.x, u_depth.y, bed) * smoothstep(u_depth.w, u_depth.z, bed);
	float t = g_time;
	vec3 a = way(h.xz, own, shoal, t - 0.2), b = way(h.xz, own, shoal, t), c = way(h.xz, own, shoal, t + 0.2);
	// a foot on the shore sends them off
	vec2 off = b.xz - g_feet.xz;
	float shy = smoothstep(4.0, 1.5, length(off)) * (1.0 - u_koi);
	b.xz += normalize(off + 1e-3) * shy * 2.0;
	float deep = mix(0.28, 1.1, own.w) + 0.25 * sin(t * 0.3 + own.w * 30.0);
	float under = land_y(b.xz) - top;
	b.y = top - min(deep, max(-under * 0.6, 0.12));
	k *= step(under, -0.25);
	vec3 f = unit(vec3(c.x - a.x, 0.0, c.z - a.z), vec3(0.0, 0.0, -1.0));
	float ph = t * (u_koi > 0.5 ? 3.4 : 11.0) * (0.8 + 0.4 * own.z) + own.w * 50.0;
	float len = u_koi > 0.5 ? 0.30 : 0.12;
	v.x += len * 0.34 * far * sin(ph - v.z / len * 1.7) + len * 0.03 * sin(ph);
	if (u_koi > 0.5 && part == 1.0) v.y += 0.02 * far * sin(t * 2.0 + own.w * 20.0);
	mat3 m = facing(f, vec3(0.0, 1.0, 0.0));
	LIFE_END(b, m, u_size * (0.75 + 0.5 * own.w) * k)
}

void fragment() {
	vec3 c = v_c;
	if (u_koi > 0.5) {
		// white, gold or slate, in patches laid over the back
		vec2 q = v_rest.xz * vec2(3.2, 1.5) + v_own.w * 17.0;
		float p = texture(g_noise, q).r * 0.6 + texture(g_noise, q * 2.0).g * 0.4;
		vec3 first = v_own.z < 0.45 ? vec3(0.62, 0.33, 0.07) : v_own.z < 0.75 ? vec3(0.055, 0.065, 0.085) : vec3(0.60, 0.50, 0.24);
		float much = v_own.z < 0.15 ? 0.40 : 0.53;
		c = mix(c, first, smoothstep(much, much + 0.04, p) * step(-0.02, v_rest.y + 0.03));
		c *= 0.84 + 0.22 * sin(v_rest.z * 260.0) * sin(v_rest.x * 300.0);
	}
	LIFE_FRAGMENT(0.4, v_aux.y)
	EMISSION += u_tint.rgb * u_glow * (0.4 + 0.6 * v_c);
}
WBW_LIGHT
