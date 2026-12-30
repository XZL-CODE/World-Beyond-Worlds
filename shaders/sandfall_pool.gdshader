// The crescent pool: still, clear at the edge, jade in the middle, and the whole sky in it.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_always, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "lib/water.gdshaderinc"
uniform vec3 u_jade = vec3(0.012, 0.050, 0.044);
uniform vec3 u_clear = vec3(1.2, 0.55, 0.60);      // absorbed per metre
varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rel = v_pos - eye;
	float d = length(rel);
	vec3 rd = rel / d;
	vec2 p = v_pos.xz;
	float dep = v_pos.y - land_y(p);
	if (dep < -0.4) discard;
	float cat = smoothstep(0.40, 0.75, texture(g_noise, p * 0.013 - TIME * 0.006).g);     // cat's-paws
	float amp = 0.05 + (0.10 + 0.22 * cat) * g_weather.x;
	vec2 sl = ripples(p, d) * amp;
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	float zw = -VERTEX.z;
	vec2 uv = SCREEN_UV;
	float thick = max(d * (view_z(uv, INV_PROJECTION_MATRIX) / zw - 1.0), 0.0);
	vec2 off = (VIEW_MATRIX * vec4(sl.x, 0.0, sl.y, 0.0)).xy * min(thick, 2.0) * 0.4 / max(zw, 1.0) * PROJECTION_MATRIX[1][1];
	float zt = view_z(uv + off, INV_PROJECTION_MATRIX);
	if (zt > zw * 1.0005) {
		uv += off;
		thick = max(d * (zt / zw - 1.0), 0.0);
	}
	vec3 below = textureLod(u_screen, uv, 0.0).rgb;
	float lit = far_sun(v_pos);
	vec3 light = g_sun_col * lit * max(g_sun_dir.y, 0.05) + sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 body = below * exp(-u_clear * min(thick, 5.0) * 0.55) + u_jade * light * (1.0 - exp(-thick * 0.6));

	float nv = max(abs(dot(n, rd)), 0.02);
	vec3 r = reflect(rd, n);
	r.y = abs(r.y) + 0.002;
	float look = first_look(FRAGCOORD.xy);
	vec4 m = mirror(VERTEX, normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz), look, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	m = calm(with_land(m, v_pos, r, mix(g_sand_a, g_sand_b, 0.5), look), FRAGCOORD.xy);
	float F = 0.03 + 0.97 * pow(max(1.0 - nv, 0.0), 4.4);
	vec3 refl = m.rgb;
	if (m.a < 1.0) refl = mix(sky_seen(r, 0.06 + 0.2 * cat * g_weather.x), m.rgb, m.a);
	vec3 col = mix(body, refl, F);
	float hush = hush_at(p);
	col = mix(col, vec3(luma(col)) * vec3(0.62, 0.66, 0.74), hush * 0.92) + wave_glow(v_pos) * 0.8;

	ALBEDO = vec3(0.0);
	EMISSION = mix(below, col, smoothstep(0.0, 0.10, thick));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.16;
	SPECULAR = 0.5;
	METALLIC = 0.0;
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	FOG = haze_at(eye, v_pos, 0.0);
	v_sun = lit * (1.0 - hush);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
