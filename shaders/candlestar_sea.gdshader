// The mirror sea: ankle deep over salt, so still that the whole sky lies in it. Drawn on the grid of core/sea.gd.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_always, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/swell.gdshaderinc"
#define MIRROR_ENDS 1600.0                // the painted sky is no thing that stands somewhere: heaven_seen() mirrors it
#include "lib/water.gdshaderinc"
#include "candlestar_heaven.gdshaderinc"

global uniform float g_time;
global uniform vec3 g_eye;
uniform vec2 u_grid = vec2(0.22, 9.2);   // as in shaders/sea.gdshader
uniform vec4 u_rings[8];                 // where something touched the water: x, z, seconds ago, strength
varying vec3 v_pos;

vec3 sea(vec2 p) { return swell(p, g_time) * 0.16 * g_sea.w; }

void vertex() {
	vec2 dir = vec2(cos(UV.x), sin(UV.x));
	float r = u_grid.x * (exp(UV.y * u_grid.y) - 1.0);
	float b = dot(g_eye.xz, dir);
	float c = dot(g_eye.xz, g_eye.xz) - g_sky.y * g_sky.y;
	r = min(r, -b + sqrt(max(b * b - c, 0.0)));
	vec2 p = g_eye.xz + dir * r;
	v_pos = vec3(p.x, g_sky.w + sea(p).x, p.y);
	VERTEX = v_pos;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

vec2 rings(vec2 p) {
	vec2 s = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec4 k = u_rings[i];
		if (k.w <= 0.001) continue;
		vec2 to = p - k.xy;
		float r = length(to) + 1e-3;
		float front = r - 0.15 - k.z * 0.95;
		s += to / r * sin(front * 11.0) * exp(-front * front * 5.0) * k.w * exp(-k.z * 0.85) * 0.11;
	}
	return s;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rel = v_pos - eye;
	float d = length(rel);
	vec3 rd = rel / d;
	vec2 p = v_pos.xz;
	float dep = max(v_pos.y - land_y(p), 0.0);
	float patchy = texture(g_noise, p * 0.0042 + TIME * 0.0011).g;
	// a breath of wind here and there, glass everywhere else
	float amp = g_sea.x * (0.12 + 1.5 * smoothstep(0.50, 0.74, patchy)) * mix(0.35, 1.0, smoothstep(0.05, 0.4, dep));
	vec2 touch = d < 40.0 ? rings(p) : vec2(0.0);
	vec2 sl = sea(p).yz + ripples(p, d) * amp + touch;
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	if (rd.y > 0.0) n = -n;

	vec2 uv = SCREEN_UV;
	float zw = -VERTEX.z;
	float thick = max(d * (view_z(uv, INV_PROJECTION_MATRIX) / zw - 1.0), 0.0);
	vec2 off = (VIEW_MATRIX * vec4(sl.x, 0.0, sl.y, 0.0)).xy * min(thick, 1.2) * 0.32 / max(zw, 1.0) * PROJECTION_MATRIX[1][1];
	float zt = view_z(uv + off, INV_PROJECTION_MATRIX);
	if (zt > zw * 1.0005) {
		uv += off;
		thick = max(d * (zt / zw - 1.0), 0.0);
	}
	vec3 below = textureLod(u_screen, uv, 0.0).rgb;
	float lit = far_sun(v_pos);
	vec3 light = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	float vert = min(thick * max(abs(rd.y), 0.02), dep * 1.5 + 0.1);
	vec3 path = exp(-g_sea_clear * (min(thick, vert * 4.0) + vert));
	vec3 body = below * path + g_sea_deep * light * (1.0 - exp(-vert * vec3(0.34, 0.26, 0.20)));

	float nv = max(abs(dot(n, rd)), 0.02);
	vec3 r = reflect(rd, n);
	r = normalize(vec3(r.x, abs(r.y) + 0.002, r.z));
	vec3 refl = heaven_seen(v_pos, r, g_sky.w - eye.y, d);         // also where the mirror covers it: its textures ask the neighbouring pixels how fine to be
	float look = first_look(FRAGCOORD.xy);
	vec4 m = mirror(VERTEX, normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz), look, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	m = calm(with_land(m, v_pos, r, vec3(0.62, 0.64, 0.67), look), FRAGCOORD.xy);
	refl = mix(refl, m.rgb, m.a);
	// a truer mirror than water is: this sea was poured to hold the sky
	// whoever flies looks down into stars, whoever wades sees the salt under their feet
	float F = mix(0.10, 0.62, smoothstep(5.0, 45.0, eye.y - v_pos.y));
	F += (1.0 - F) * pow(max(1.0 - nv, 0.0), 2.7);
	F = mix(F, 1.0, smoothstep(g_sky.y - 130.0, g_sky.y - 4.0, length(p)));      // at its rim it meets the paper: nothing but mirror there
	F *= smoothstep(0.0, 0.05, dep + 0.012);
	vec3 col = mix(body, refl * vec3(0.93, 0.95, 0.98), F);

	float hush = hush_at(p);
	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush * 0.92);
	col += wave_glow(v_pos) * 0.5 + length(touch) * g_amb_up * 0.35;

	ALBEDO = vec3(0.0);
	EMISSION = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.16;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = 0.0;                          // the flame is in the mirror already
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
