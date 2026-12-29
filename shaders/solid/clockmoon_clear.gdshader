// A block of clear lake ice: blue where it is thick, white in its cracks and along its edges, and what froze inside shows through.
// Flat facets come from the model's own normals. CUSTOM0.x (wear) makes it milkier.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, world_vertex_coords;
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
	vec3 way = refract(rd, n, 0.76);
	float nv = sat(-dot(n, rd));
	float rim = pow(max(1.0 - nv, 0.0), 3.0);
	// two veils of cracks and bubbles, one near the skin, one deep, that slide against each other as one walks round
	float veil = 0.0;
	for (int k = 0; k < 2; k++) {
		vec3 q = v_pos + way * (0.10 + 0.34 * float(k));
		float vein = abs(texture(g_noise, q.xy * 0.42 + q.z * 0.33 + 0.37 * float(k)).r - 0.5);
		float cloudy = texture(g_noise, q.zy * 0.27 + q.x * 0.21 + 0.61 * float(k)).g;
		veil += smoothstep(0.030, 0.0, vein) * 0.34 + smoothstep(0.56, 0.86, cloudy) * 0.30;
	}
	float frost = smoothstep(0.35, 0.95, n.y) * 0.45 + smoothstep(0.62, 0.8, texture(g_noise, v_pos.xy * 0.9 + v_pos.z).b) * 0.12;
	vec3 deep = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	vec3 white = vec3(0.74, 0.82, 0.88);
	float milk = sat(0.5 * veil + frost + 0.5 * v_milk);
	vec3 body = mix(deep * vec3(0.34, 0.50, 0.62), white, milk) * (sky_light(n) + g_sun_col * (0.05 + 0.12 * sat(dot(n, g_sun_dir)))) * 1.5;
	vec3 r = reflect(rd, n);
	vec3 sky = mix(g_amb_down * 0.4, sky_seen(r, 0.2), smoothstep(-0.25, 0.2, r.y));
	float F = 0.04 + 0.6 * rim;
	float shine = pow(sat(dot(n, normalize(g_sun_dir - rd))), 160.0) * 2.0;
	// blue enough to be seen in front of snow, or its cap of snow hangs in the air
	float a = clamp(0.50 + 0.35 * milk + F * 0.6, 0.0, 0.94);
	vec3 c = mix(body, sky, F * 0.7) + g_sun_col * shine;
	c += deep * wave_glow(v_pos);
	float hush = hush_at(v_pos.xz);
	ALBEDO = mix(c, vec3(luma(c)) * vec3(0.60, 0.64, 0.70), hush * 0.9);
	ALPHA = a;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
