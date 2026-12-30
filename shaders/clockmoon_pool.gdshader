// A hot spring: milky blue-green water, dark at the rim, trembling where it wells up.
shader_type spatial;
render_mode cull_back, world_vertex_coords, depth_draw_always, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/water.gdshaderinc"
varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	if (length(UV - 0.5) > 0.5) discard;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rel = v_pos - eye;
	float d = length(rel);
	vec3 rd = rel / d;
	vec2 p = v_pos.xz;
	float deep = max(v_pos.y - land_y(p), 0.0);
	vec2 sl = ripples(p * 1.6, d) * 0.10;
	// rings where bubbles come up
	vec2 id = floor(p * 0.45);
	vec2 at = (id + 0.25 + 0.5 * hash22(id)) / 0.45;
	float beat = fract(TIME * 0.35 + hash12(id + 5.0));
	float l = distance(p, at);
	sl += normalize(p - at + 1e-4) * cos((l - beat * 0.9) * 26.0) * exp(-pow(abs((l - beat * 0.9) * 6.0), 2.0)) * (1.0 - beat) * 0.22;
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	float lit = far_sun(v_pos);
	vec3 day = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 below = textureLod(u_screen, SCREEN_UV, 0.0).rgb;
	vec3 milk = mix(vec3(0.10, 0.36, 0.36), vec3(0.16, 0.50, 0.50), texture(g_noise, p * 0.12 + TIME * 0.008).r) * day / PI;
	vec3 body = mix(below * vec3(0.55, 0.75, 0.75), milk, 1.0 - exp(-deep * 3.6));
	vec3 r = reflect(rd, n);
	r.y = abs(r.y) + 0.002;
	float look = first_look(FRAGCOORD.xy);
	vec4 m = mirror(VERTEX, normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz), look, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	m = calm(with_land(m, v_pos, r, vec3(0.50, 0.56, 0.66), look), FRAGCOORD.xy);
	vec3 refl = m.rgb;
	if (m.a < 1.0) refl = mix(sky_seen(r, 0.12), m.rgb, m.a);
	float F = 0.03 + 0.80 * pow(max(1.0 - max(-dot(n, rd), 0.02), 0.0), 4.5);
	vec3 col = mix(body, refl, F);
	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush_at(p) * 0.92) + wave_glow(v_pos) * 0.5;
	ALBEDO = vec3(0.0);
	EMISSION = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.5;
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = 0.0;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
