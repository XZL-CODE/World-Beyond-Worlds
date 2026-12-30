// The ground of the Sandfall: rippled sand, layered sandstone, cracked river clay. Lifted from flat chunks the way ground.gdshader does.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "sandfall_stone.gdshaderinc"

global uniform vec3 g_eye;
uniform float u_reach = 56.0;    // where the finest level hands over; each next level doubles it
uniform float u_ripples = 1.0;   // how deep the wind has combed the sand
uniform float u_crag = 1.0;      // how far steep rock is broken up
uniform float u_flow = 1.0;      // sand running down from under the falling thread
uniform vec2 u_wind = vec2(0.970, 0.242);
varying vec3 v_pos;

void vertex() {
	float side = MODEL_MATRIX[0].x;
	vec2 origin = MODEL_MATRIX[3].xz;
	float skirt = VERTEX.y;
	vec2 at = (VERTEX.xz - origin) / side;
	vec2 g = round(at * UV.x);
	float reach = u_reach * exp2(UV.y);
	float far = distance(g_eye.xz, origin + side * 0.5);
	float morph = smoothstep(reach * 0.70, reach * 0.97, far);
	g -= fract(g * 0.5) * 2.0 * morph;
	vec2 p = origin + g * side / UV.x;
	float y = land_y(p);
	vec3 n = land_normal(p, 0.0);
	vec3 q = vec3(p.x, y, p.y);
	float sand = textureLod(g_mask, p / g_land.x + 0.5, 0.0).b;
	// not right before the eye: the camera keeps clear of the ground, not of what is broken out of it
	float crag = u_crag * smoothstep(0.74, 0.50, n.y) * (1.0 - smoothstep(60.0, 105.0, distance(g_eye, q))) * smoothstep(0.5, 3.0, distance(g_eye, q)) * smoothstep(0.7, 0.3, sand);
	if (crag > 0.0) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		float c = textureLod(g_rock, q.zy * 0.09, 2.0).g * w.x + textureLod(g_rock, q.xz * 0.09, 2.0).g * w.y + textureLod(g_rock, q.xy * 0.09, 2.0).g * w.z;
		float ledge = textureLod(g_noise, vec2(q.y * 0.047, 0.71), 0.0).r;
		q += n * ((c - 0.62) * 1.3 + (ledge - 0.5) * 1.5 - 0.5) * crag;
	}
	VERTEX = land_skirt(q, n, skirt, at);
	v_pos = mix(q, VERTEX, smoothstep(0.85, 0.6, n.y));
	NORMAL = n;
}

// one set of ripples: x the push on the normal along the wind, y light on crests, dark in troughs
vec2 comb(vec2 q, float length_m, float bent) {
	float a = (dot(q, u_wind) + bent) * TAU / length_m;
	float k = 1.0 - smoothstep(0.7, 2.4, fwidth(a));
	return vec2(cos(a) + 0.55 * cos(2.0 * a + 0.9), sin(a)) * k;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 rd = p - eye;
	float d = length(rd);
	rd /= d;
	vec3 n = land_normal(p.xz, d);
	vec3 face = land_face(VERTEX, INV_VIEW_MATRIX);
	vec4 m = land_mask(p.xz);
	float big = texture(g_noise, p.xz * 0.0052).g;
	float mid = texture(g_noise, p.xz * 0.043).r;
	float fine = texture(g_noise, p.xz * 0.71).g;
	float peb = texture(g_noise, p.xz * 0.93).b;

	// stone, bare only where nothing covers it
	float sandy = smoothstep(0.28, 0.62, m.b + (mid - 0.5) * 0.35 + (fine - 0.5) * 0.18) * smoothstep(0.55, 0.70, n.y);
	vec3 nn = vec3(0.0);
	float cav = 0.6;
	vec3 stone = vec3(0.0);
	if (sandy < 0.995) {
		stone = sandstone_from(p, n, tri_w_on(n, face), d, nn, cav);
		// river clay and gravel on level ground
		float clay = smoothstep(0.965, 0.99, n.y) * smoothstep(17.0, 14.0, p.y);
		vec3 pan = mix(vec3(0.42, 0.285, 0.195), vec3(0.60, 0.455, 0.33), mid) * (0.72 + 0.5 * smoothstep(0.16, 0.42, peb)) * (0.85 + 0.3 * fine);
		stone = mix(stone, pan, clay * 0.92);
		nn *= 1.0 - 0.75 * clay;
		cav = mix(cav, 0.8, clay);
	}

	// sand
	vec3 down = normalize(vec3(n.x, 0.0, n.z) + 1e-5);
	float steep = 1.0 - n.y;
	float slip = smoothstep(0.105, 0.14, steep) * smoothstep(0.1, 0.6, dot(down.xz, u_wind));
	float bent = 3.4 * texture(g_noise, p.xz * 0.0047).r + 0.95 * texture(g_noise, p.xz * 0.023 + 0.3).g + p.y * 0.12;
	float worn = smoothstep(0.25, 0.75, m.r + (fine - 0.5) * 0.45);
	float combed = u_ripples * (1.0 - slip) * (1.0 - 0.8 * worn) * (0.25 + 0.75 * smoothstep(0.32, 0.62, texture(g_noise, p.xz * 0.027 + 0.6).r));
	vec2 r1 = comb(p.xz, 0.30, bent);
	vec2 r2 = comb(p.xz, 2.9, bent * 2.2);
	vec3 sand = mix(g_sand_a, g_sand_b, smoothstep(0.15, 0.85, big * 0.55 + mid * 0.45));
	sand = mix(sand, sand * vec3(1.02, 0.80, 0.66), smoothstep(120.0, 420.0, p.x + (big - 0.5) * 260.0) * 0.8);
	sand *= 0.93 + 0.14 * fine;
	sand *= 1.0 + (0.06 * r1.y + 0.045 * r2.y) * combed;
	vec3 push = vec3(u_wind.x, 0.0, u_wind.y) * (r1.x * 0.135 + r2.x * 0.05) * combed;
	// tongues of sand that have slid down the lee
	// (broad and wandering, here and there only: fine straight lines all the way down look like a stretched picture)
	float across = dot(p.xz, vec2(-u_wind.y, u_wind.x)) + 5.0 * (mid - 0.5);
	float some = slip * (0.25 + 0.75 * smoothstep(0.38, 0.62, texture(g_noise, p.xz * 0.019 + 0.4).g));
	float tongue = texture(g_noise, vec2(across * 0.17, p.y * 0.085), 1.5).r;
	sand *= 1.0 + some * (tongue - 0.5) * 0.20;
	push += vec3(-u_wind.y, 0.0, u_wind.x) * (texture(g_noise, vec2(across * 0.17 + 0.02, p.y * 0.085), 1.5).r - tongue) * 1.1 * some * smoothstep(90.0, 20.0, d);
	// and little avalanches that never stop under the falling thread
	float r = length(p.xz);
	if (u_flow > 0.0 && r < 150.0) {
		float a = atan(p.z, p.x) * 9.0 / PI;
		float k = u_flow * smoothstep(150.0, 18.0, r) * smoothstep(0.05, 0.12, steep);
		float run = texture(g_noise, vec2(a, r * 0.016 - TIME * 0.11)).r * 0.6 + texture(g_noise, vec2(a * 3.0, r * 0.043 - TIME * 0.33)).g * 0.4;
		float sheet = smoothstep(0.52, 0.72, run) * k * mix(0.45, 1.0, smoothstep(260.0, 60.0, d));
		sand *= 1.0 + 0.30 * sheet;
		push = mix(push, down * (run - 0.5) * 0.9, sheet);
	}
	// trodden sand
	vec3 path = mix(g_path_a, g_path_b, fine * 0.6 + mid * 0.4) * (0.82 + 0.3 * peb);
	sand = mix(sand, path, worn * 0.6);
	push += (texture(g_noise, p.xz * 1.1).rgb - 0.5) * vec3(0.5, 0.0, 0.5) * worn * smoothstep(40.0, 6.0, d);
	// single grains catch the sun
	vec2 grain = p.xz * 90.0;
	vec2 cell = floor(grain);
	float wide = clamp(length(fwidth(grain)), 0.10, 0.5);      // about a pixel, and never the whole square
	float glint = step(0.9975, hash12(cell)) * smoothstep(wide, wide * 0.4, length(grain - cell - 0.5)) * smoothstep(8.0, 2.0, d) * step(0.55, fract(hash12(cell + 7.0) + dot(rd, vec3(3.1, 5.7, 4.3))));

	vec3 c = mix(stone, sand, sandy);
	c = mix(c, path, worn * (1.0 - sandy) * smoothstep(0.55, 0.75, n.y) * 0.7);
	// what little grows
	float turf = smoothstep(0.80, 0.92, n.y) * smoothstep(0.10, 0.45, m.g + (fine - 0.5) * 0.3) * (1.0 - worn);
	c = mix(c, turf_col(p.xz, m.g) * (0.62 + 0.55 * fine), turf);
	vec3 s = normalize(n + mix(nn, push, sandy) * mix(1.0, 0.25, turf));

	ALBEDO = hushed(c, p.xz);
	ROUGHNESS = 0.94;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = m.a * mix(0.45 + 0.6 * cav, 1.0, sandy);
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(s);
	v_rad = sky_light(s) * PI * 0.4;
	float lit = far_sun(p);
	EMISSION = c * wave_glow(p) + wave_glow(p) * 0.12 + wall_light(c, m.a) * mix(wall_light_to(s, cav), 1.0, sandy) + g_sun_col * glint * lit * sandy * 0.8 * sat(dot(n, g_sun_dir));
	FOG = haze_at(eye, p, 0.0);
	v_sun = lit;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
