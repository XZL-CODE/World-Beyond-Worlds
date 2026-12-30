// The sea: a polar grid centred on the camera, lifted by the swell and cut off at the glass.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_always, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/swell.gdshaderinc"
global uniform float g_time;
global uniform vec3 g_rock_warm;
global uniform vec3 g_rock_cool;
global uniform vec4 g_rock_mix;
#include "lib/water.gdshaderinc"

global uniform vec3 g_eye;
uniform vec2 u_grid = vec2(0.22, 9.2);   // inner radius, log of the outer over it
uniform float u_shore = 1.0;             // surf along the coast, 0..1
uniform float u_rim = 0.0;               // light caught where the water touches the glass: from high up one sees by it how round the sea is
varying vec3 v_pos;

vec3 sea(vec2 p, float bed) {
	return swell(p, g_time) * mix(0.16, 1.0, smoothstep(-0.2, -5.5, bed)) * g_sea.w;
}

void vertex() {
	vec2 dir = vec2(cos(UV.x), sin(UV.x));
	float r = u_grid.x * (exp(UV.y * u_grid.y) - 1.0);
	float b = dot(g_eye.xz, dir);
	float c = dot(g_eye.xz, g_eye.xz) - g_sky.y * g_sky.y;
	r = min(r, -b + sqrt(max(b * b - c, 0.0)));
	vec2 p = g_eye.xz + dir * r;
	v_pos = vec3(p.x, g_sky.w + sea(p, land_y(p) - g_sky.w).x, p.y);
	VERTEX = v_pos;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rel = v_pos - eye;
	float d = length(rel);
	vec3 rd = rel / d;
	vec2 p = v_pos.xz;
	float bed = land_y(p) - g_sky.w;
	float dep = max(v_pos.y - g_sky.w - bed, 0.0);
	vec3 sw = sea(p, bed);
	float patchy = texture(g_noise, p * 0.0042 + TIME * 0.0011).g;
	float amp = g_sea.x * (0.55 + 0.9 * patchy) * mix(0.45, 1.0, smoothstep(0.1, 3.5, dep));
	vec2 sl = sw.yz + ripples(p, d) * amp;
	float lost = sat(log2(1.0 + d * 0.03) * 0.24);
	float sigma = g_sea.z + amp * 0.15 * lost;
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	if (rd.y > 0.0) n = -n;

	// what lies under: look through the surface, a little bent
	vec2 uv = SCREEN_UV;
	float zw = -VERTEX.z;
	float zo = view_z(uv, INV_PROJECTION_MATRIX);
	float thick = max(d * (zo / zw - 1.0), 0.0);
	vec2 off = (VIEW_MATRIX * vec4(sl.x, 0.0, sl.y, 0.0)).xy * min(thick, 2.6) * 0.32 / max(zw, 1.0) * PROJECTION_MATRIX[1][1];
	off *= smoothstep(vec2(0.0), max(vec2(0.05), 3.0 * abs(off)), min(uv, 1.0 - uv));
	// the last fingers' breadth of water is clear: where two meshes meet on a flat beach their line is a saw, and a white edge would draw it
	float film = smoothstep(0.0, 0.07, max(d * (zo / zw - 1.0), 0.0) * max(abs(rd.y), 0.02));
	float zt = view_z(uv + off, INV_PROJECTION_MATRIX);
	if (zt > zw * 1.0005) {
		uv += off;
		thick = max(d * (zt / zw - 1.0), 0.0);
	}
	vec3 below = textureLod(u_screen, uv, 0.0).rgb;
	float vert = thick * max(abs(rd.y), 0.02);

	float lit = far_sun(v_pos);
	vec3 light = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 milk = g_sea_deep * light * (0.7 + 0.6 * patchy);
	float back = pow(sat(dot(rd, g_sun_dir) * 0.5 + 0.5), 3.0) * sat(g_sun_dir.y * 4.0 + 0.3);
	float crest = sat((sw.x * 1.6 + length(sl) * 0.9) * g_sea.x + 0.10);
	milk += vec3(0.02, 0.13, 0.115) * g_sun_col * lit * back * crest * 0.5;
	vec3 path = exp(-g_sea_clear * (thick + vert * 0.8));
	vec3 body = below * path + milk * (1.0 - exp(-thick * vec3(0.42, 0.30, 0.27)));

	// what lies above, mirrored
	float nv = clamp(abs(dot(n, rd)), 0.02, 1.0);
	vec3 r = reflect(rd, n);
	r.y = abs(r.y) + 0.002;
	vec3 rv = normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz);
	float look = first_look(FRAGCOORD.xy);
	vec4 m = mirror(VERTEX, rv, look, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	m = calm(with_land(m, v_pos, r, mix(mix(g_rock_cool, g_rock_warm, 0.5) * g_rock_mix.w, g_grass_b, 0.4), look), FRAGCOORD.xy);
	vec3 refl = m.rgb;
	if (m.a < 1.0) refl = mix(sky_seen(r, clamp(sigma * 1.6, 0.05, 0.95)), m.rgb, m.a);
	float F = 0.02 + 0.98 * pow(max(1.0 - nv, 0.0), 5.0 * exp(-2.69 * sigma)) / (1.0 + 22.7 * pow(max(sigma, 0.0), 1.5));
	vec3 col = mix(body, refl, F);

	// surf: rings that push up the shore with a sharp front and lace behind it
	float cap = smoothstep(0.80, 1.35, length(sl) * 2.1 + patchy * 0.5) * g_sea.y;
	float contact = smoothstep(0.10, 0.0, vert) * step(zw, zo) * smoothstep(60.0, 14.0, d);
	float foam = 0.0;
	if (dep < 3.2 || contact > 0.0 || cap > 0.0) {     // over deeper water the surf comes to less than the 0.06 taken off it
		vec2 q = p + sl * 0.5 + TIME * vec2(0.02, 0.013);
		float coarse = smoothstep(0.42, 0.86, texture(g_noise, q * 0.16).b);
		float web = max(coarse, 0.8 * smoothstep(0.45, 0.85, texture(g_noise, q * 0.47 + 0.3).b));
		float phase = dep * 1.15 + TIME * 0.13 + patchy * 1.6 + texture(g_noise, p * 0.021).r * 1.4;
		float fr = fract(phase);
		float front = smoothstep(0.0, 0.07, fr) * smoothstep(0.8, 0.07, fr);
		float shore = u_shore * (exp(-dep * 1.05) * front * (0.16 + web) * 1.35 + smoothstep(0.24, 0.0, dep) * 0.6) * smoothstep(240.0, 90.0, d);
		foam = sat(max(shore - 0.06, contact * (0.12 + 0.75 * web)) + cap * (0.3 + web));
	}

	float hush = hush_at(p);
	foam *= film;
	col = mix(below, col, film);
	col = mix(col, vec3(0.80, 0.83, 0.82) * light / PI, foam * 0.92);
	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush * 0.92);
	col += wave_glow(v_pos) * 0.8;
	if (u_rim > 0.0) {
		float gap = g_sky.y - length(p) + (patchy - 0.5) * 4.0;
		col += vec3(0.62, 0.86, 0.76) * light / PI * u_rim * (smoothstep(7.0, 1.0, gap) + 0.16 * smoothstep(46.0, 0.0, gap));
	}

	ALBEDO = vec3(0.0);
	EMISSION = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = sqrt(clamp(sigma * 1.35, 0.05, 0.6));
	SPECULAR = 0.5;
	METALLIC = 0.0;
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = lit * (1.0 - foam) * (1.0 - hush) * film;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
