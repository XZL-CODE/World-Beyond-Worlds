// Who walks over the sand out there: like giant.gdshader, with feet in the dust the wind drives, and lost in the haze over sand instead of
// water. A camel gets its walk here: the standing model of World 3 is bent at hip, knee and neck, see worlds/celadon/passer.gd.
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
#include "lib/outer.gdshaderinc"
global uniform float g_lamps;
uniform float u_level = -200.0;           // how high that sand lies
uniform float u_camel = 0.0;              // 1: a camel
uniform float u_young = 0.0;              // 1: one whose humps have not grown yet
uniform vec3 u_legs[4];                   // left fore, right fore, left hind, right hind: how far hip and shank are turned, and how much the leg is stretched
uniform vec2 u_neck;                      // up, and to the side
instance uniform float i_lamp = 0.0;      // these three as in giant.gdshader
instance uniform float i_air = 0.5;
instance uniform vec2 i_lost = vec2(1e6, 2e6);
varying vec3 v_pos;
varying vec3 v_n;
varying float v_lit;

vec3 bent(vec3 p, float a) { return vec3(p.x, p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a)); }

// The joints of the model: a shoulder or hip (y, z) and the knee or hock below it.
void walk(inout vec3 p, inout vec3 n) {
	bool hind = p.z > 0.0;
	vec4 joint = hind ? vec4(1.30, 0.62, 0.64, 0.82) : vec4(1.25, -0.60, 0.68, -0.625);
	vec3 leg = u_legs[(hind ? 2 : 0) + (p.x > 0.0 ? 1 : 0)];
	float on = smoothstep(0.02, 0.12, abs(p.x)) * (hind ? smoothstep(1.34, 0.94, p.y) * smoothstep(0.30, 0.42, p.z) : smoothstep(1.24, 0.88, p.y) * smoothstep(-0.28, -0.44, p.z) * smoothstep(-1.00, -0.86, p.z));
	vec3 neck = vec3(0.0, 1.36, -0.75);
	float far = (1.0 - on) * smoothstep(-0.78, -1.50, p.z);
	if (u_young > 0.5 && p.z > -0.75) p.y = min(p.y, 1.62) + max(p.y - 1.62, 0.0) * 0.45;
	if (on > 0.0) {
		vec3 hip = vec3(0.0, joint.xy), knee = vec3(0.0, joint.zw);
		vec3 q = p - hip, k = p - knee, to = knee - hip;
		q.y *= leg.z;
		k.y *= leg.z;
		to.y *= leg.z;
		float low = smoothstep(joint.z + 0.10, joint.z - 0.10, p.y);
		vec3 at = mix(hip + bent(q, leg.x), hip + bent(to, leg.x) + bent(k, leg.y), low);
		n = mix(n, mix(bent(n, leg.x), bent(n, leg.y), low), on);
		p = mix(p, at, on);
	}
	if (far > 0.0) {
		vec2 a = u_neck * far;
		vec3 q = bent(p - neck, a.x), m = bent(n, a.x);
		float s = sin(a.y), c = cos(a.y);
		p = neck + vec3(q.x * c + q.z * s, q.y, q.z * c - q.x * s);
		n = vec3(m.x * c + m.z * s, m.y, m.z * c - m.x * s);
	}
}

void vertex() {
	if (u_camel > 0.5) walk(VERTEX, NORMAL);
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = mat3(MODEL_MATRIX) * NORMAL;
	v_lit = CUSTOM0.y * i_lamp * g_lamps;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 v = v_pos - eye, vx = dFdx(v_pos), vy = dFdy(v_pos), d = normalize(v);
	vec3 n = normalize(v_n) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 lit = c * (sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8) * mix(0.6, 1.0, COLOR.a);
	lit += c * vec3(1.0, 0.66, 0.36) * v_lit;
	vec4 air = haze_at(eye, v_pos, 1.0);
	lit = mix(air.rgb, lit, pow(max(1.0 - air.a, 1e-4), i_air));
	// seen from low down, the mist of the valley lies before their legs
	lit = mix(lit, haze_col(d), min(g_haze.y * 75.0, 0.8) * exp(-max(eye.y, 0.0) / 50.0) * smoothstep(400.0, 60.0, v_pos.y));
	float dust = 0.65 * smoothstep(u_level + 60.0, u_level, v_pos.y);
	float lost = smoothstep(i_lost.x, i_lost.y, length(v));
	if (dust > 0.0 || (lost > 0.0 && d.y < 0.0)) {
		vec3 sand = outer_sand(v, vx, vy, eye, u_level);
		lit = mix(lit, sand, dust);
		if (d.y < 0.0) lit = mix(lit, mix(haze_col(d) * 0.92, sand, smoothstep(-0.004, -0.03, d.y)), lost);
	}
	if (d.y >= 0.0 && lost > 0.0) {
		vec4 cl = clouds(d);
		lit = mix(lit, cl.rgb + cl.a * sky_base(d, 0.25), lost);
	}
	ALBEDO = lit;
	FOG = vec4(0.0);
}
