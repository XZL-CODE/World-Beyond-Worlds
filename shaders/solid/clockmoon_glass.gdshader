// The bulbs of the hourglass: like the other old glass, but the clock in the sky only leaves a thin, soft mark on it,
// or it would stand as a white cloud over the little desert.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
#include "../lib/air.gdshaderinc"

varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	n = normalize(n + (textureLod(g_noise, UV * 0.55, 1.0).rgb - 0.5) * 0.10);
	float rim = pow(max(1.0 - sat(-dot(n, rd)), 0.0), 3.0);
	float F = 0.03 + 0.75 * rim;
	vec3 r = reflect(rd, n);
	vec3 sky = mix(g_amb_down * 0.35, sky_seen(r, 0.25), smoothstep(-0.25, 0.2, r.y));
	float shine = FRONT_FACING ? pow(sat(dot(n, normalize(g_sun_dir - rd))), 2400.0) * 0.30 : 0.0;
	vec3 body = COLOR.rgb * COLOR.rgb * (sky_light(n) * 3.0 + g_sun_col * 0.10);
	float thick = 0.035 + 0.30 * rim;
	vec3 light = sky * F + body * thick + g_sun_col * shine;
	float a = clamp(F * 0.8 + thick, 0.0, 0.92);
	a = max(a, min(luma(light) * 0.6, 0.95));
	if (!FRONT_FACING) {
		a *= 0.5;
		light *= 0.5;
	}
	vec3 c = light / max(a, 0.02);
	ALBEDO = mix(c, vec3(luma(c)) * vec3(0.60, 0.64, 0.70), hush_at(v_pos.xz) * 0.9);
	ALPHA = a;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
