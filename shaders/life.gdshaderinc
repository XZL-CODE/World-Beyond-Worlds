// What all small animals share: where they are (worked out from the clock alone, nothing is told frame by frame), how they lie in
// their flight, and how light falls on them. Each instance stands at its home without turning; INSTANCE_CUSTOM holds four numbers
// of its own. core/life.gd sets the uniforms. A shader file writes way() and pose() and ends with LIFE_FRAGMENT.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/swell.gdshaderinc"
global uniform float g_time;
global uniform vec3 g_eye;
global uniform vec4 g_feet;
global uniform vec4 g_sea;
global uniform float g_lamps;
uniform float u_out = 1.0;          // how many of them are out at this hour
uniform float u_size = 1.0;
uniform vec4 u_tint : source_color = vec4(1.0);
uniform float u_glow = 0.0;

varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_c;
varying vec3 v_rest;
varying vec4 v_aux;
varying flat vec4 v_own;

float water_y(vec2 p) {
	return g_sky.w + swell(p, g_time).x * mix(0.16, 1.0, smoothstep(-0.2, -5.5, land_y(p) - g_sky.w)) * g_sea.w;
}
float floor_y(vec2 p) { return max(land_y(p), g_sky.w); }
// a home that repeats every `cell` metres, so there is always one near the traveller; y: how far it is from the edge, 0..1
vec3 near_home(vec2 h, float cell) {
	vec2 p = h * cell;
	p += floor((g_eye.xz - p) / cell + 0.5) * cell;
	vec2 e = abs(p - g_eye.xz) / cell;
	return vec3(p.x, smoothstep(0.5, 0.42, max(e.x, e.y)), p.y);
}
float is_out(float h) { return smoothstep(h - 0.08, h, u_out * 1.08 - 0.02); }
mat2 spin(float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); }
vec3 unit(vec3 v, vec3 other) { float l = length(v); return l > 1e-4 ? v / l : other; }

// turns a thing that looks along -z to look along f with its back towards up
mat3 facing(vec3 f, vec3 up) {
	vec3 x = unit(cross(f, up), vec3(1.0, 0.0, 0.0));
	return mat3(x, cross(x, f), -f);
}
#define LIFE_START vec3 home = MODEL_MATRIX[3].xyz; vec3 v = VERTEX - home; vec3 n = NORMAL; v_rest = v; v_aux = CUSTOM0; v_own = INSTANCE_CUSTOM; \
	float side = v.x < 0.0 ? -1.0 : 1.0; float part = floor(CUSTOM0.w * 4.0 + 0.5); float far = CUSTOM0.x; vec4 own = INSTANCE_CUSTOM;
#define LIFE_END(at, m, size) \
	v = m * v; v_n = normalize(m * n); v_c = COLOR.rgb * COLOR.rgb * u_tint.rgb; \
	v_pos = at + v * (size); VERTEX = v_pos; NORMAL = v_n;

// beats a wing part up and down round the body's long axis, the outer half a little later
void beat(inout vec3 v, inout vec3 n, float side, float far, float a, float late) {
	mat2 r = spin(side * mix(a, late, far));
	v.xy = r * v.xy;
	n.xy = r * n.xy;
}

#define LIFE_FRAGMENT(rough, thin) \
	vec3 eye = CAMERA_POSITION_WORLD; vec3 rd = normalize(v_pos - eye); \
	vec3 n = normalize(v_n); if (!FRONT_FACING) n = -n; \
	float hush = hush_at(v_pos.xz); \
	c = mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), hush * 0.9); \
	ALBEDO = c; ROUGHNESS = rough; METALLIC = 0.0; SPECULAR = 0.4; AO = 1.0; AO_LIGHT_AFFECT = 0.0; \
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); \
	IRRADIANCE = vec4(sky_light(n), 1.0); \
	RADIANCE = vec4(sky_light(reflect(rd, n)) * PI * 0.5, 1.0); \
	EMISSION = c * u_glow + c * wave_glow(v_pos); \
	FOG = haze_at(eye, v_pos, 0.0); \
	v_sun = far_sun(v_pos); v_trans = thin;
