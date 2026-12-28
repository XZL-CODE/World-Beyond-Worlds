// Old blown glass: nearly nothing where you look straight through, a pale rim, a soft picture of the sky, one highlight.
// Vertex colour tints it. CUSTOM0.x (wear) makes it milkier: bubbles, seeds, inner skins.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
#include "../lib/air.gdshaderinc"
instance uniform vec4 i_tint : source_color = vec4(1.0);

varying vec3 v_pos;
varying vec3 v_n;
varying float v_milk;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_milk = CUSTOM0.x;
}

void fragment() {
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	// hand-blown: the surface is never quite even. On the wall of a whole world that would break the sun's highlight into flames
	float d = distance(v_pos, CAMERA_POSITION_WORLD);
	float vast = smoothstep(35.0, 90.0, d);
	vec3 uneven = textureLod(g_noise, UV * 0.55, 1.0).rgb - 0.5;
	n = normalize(n + uneven * mix(0.22, 0.05, vast));
	float nv = sat(-dot(n, rd));
	float rim = pow(max(1.0 - nv, 0.0), 3.2);
	float F = 0.035 + 0.75 * rim;
	vec3 tint = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	vec3 r = reflect(rd, n);
	vec3 sky = mix(g_amb_down * 0.35, sky_seen(r, 0.25), smoothstep(-0.25, 0.2, r.y));
	vec3 h = normalize(g_sun_dir - rd);
	// right before the lens the glint of the moon would be a white cloud
	float shine = pow(sat(dot(n, h)), 420.0) * mix(5.0, 0.5, vast) * smoothstep(0.4, 2.4, d) + pow(sat(dot(n, h)), 40.0) * 0.10 * smoothstep(0.0, 1.0, d);
	// light that has wandered inside the wall of the glass comes out green
	vec3 body = tint * (sky_light(n) * 3.0 + g_sun_col * 0.10);
	float thick = 0.045 + 0.30 * rim + 0.35 * v_milk;
	vec3 light = sky * F + body * thick + g_sun_col * shine * (FRONT_FACING ? 1.0 : 0.25);
	float a = clamp(F * 0.8 + thick, 0.0, 0.92);
	a = max(a, min(luma(light) * 0.6, 0.95));
	if (!FRONT_FACING) {
		a *= 0.5;
		light *= 0.5;
	}
	vec3 c = light / max(a, 0.02);
	float hush = hush_at(v_pos.xz);
	ALBEDO = mix(c, vec3(luma(c)) * vec3(0.60, 0.64, 0.70), hush * 0.9);
	ALPHA = a;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
