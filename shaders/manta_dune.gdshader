// The ground lifting where the manta swims beneath it: a sheet laid over the land that rises in a ridge above its back, and two low
// banks that close behind it. Coloured with the sums of sandfall_ground.gdshader, so that it is the same sand.
shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "manta_track.gdshaderinc"
uniform vec4 u_ridge = vec4(0.0, 3.4, 0.0, 0.0);      // how high, how wide; how deep the banks behind it; how far apart they run
uniform vec4 u_bed = vec4(0.0);                        // sand heaped round it while it lies: place x z, turned, how much
uniform vec2 u_wind = vec2(0.970, 0.242);
varying vec3 v_pos;
varying vec3 v_n;
varying vec2 v_fresh;              // sand that has just been turned over, and how high it stands

float raised(vec2 p, out float fresh) {
	float best = 1e6, age = 9.0, far = 0.0, plough = 0.0, lead = 0.0;
	for (int i = 0; i < 40; i++) {
		vec2 a = u_track[i].xz, b = u_track[i + 1].xz;
		vec2 ab = b - a;
		float l = dot(ab, ab);
		if (l < 1e-5) continue;
		float k = dot(p - a, ab) / l;
		float t = clamp(k, 0.0, 1.0);
		float r = distance(p, a + ab * t);
		if (r < best) {
			best = r;
			age = mix(u_track[i].w, u_track[i + 1].w, t);
			plough = mix(u_did[i].z, u_did[i + 1].z, t);
			lead = i == 0 ? max(-k * sqrt(l), 0.0) : 0.0;
		}
	}
	if (best > 60.0) { fresh = 0.0; return 0.0; }
	float side = sqrt(max(best * best - lead * lead, 0.0));
	float w = u_ridge.y;
	float front = exp(-lead * lead / (w * w * 0.55));
	float hump = u_ridge.x * exp(-side * side / (w * w)) * front * exp(-age * age * 1.5) * plough;
	float bank = (side - u_ridge.w - age * 0.8) / (0.8 + 0.5 * age);
	float banks = u_ridge.z * exp(-bank * bank) * smoothstep(0.0, 0.25, age) * exp(-age * 0.95) * plough;
	fresh = smoothstep(u_ridge.w + 1.5, u_ridge.w - 0.5, side - age) * exp(-age * 0.7) * plough * front;
	return hump + banks;
}

// a low drift against its flanks and between its wings
float drift(vec2 p) {
	if (u_bed.w < 0.001) return 0.0;
	vec2 q = p - u_bed.xy;
	float c = cos(u_bed.z), s = sin(u_bed.z);
	q = vec2(q.x * c - q.y * s, q.x * s + q.y * c);
	float x = abs(q.x);
	float f = -4.6 + 0.030 * x * x * 1.55, r = 4.4 - 0.75 * min(x, 3.0);
	float past = max(f - q.y, q.y - r) / 1.3;
	float out_ = max(x - 10.5, 0.0);
	return u_bed.w * 0.42 * exp(-past * past - out_ * out_ * 0.6) * (0.5 + texture(g_noise, p * 0.11).r);
}

float height(vec2 p, out float fresh) {
	float h = raised(p, fresh) + drift(p);
	float sandy = smoothstep(0.15, 0.6, textureLod(g_mask, p / g_land.x + 0.5, 0.0).b);
	h *= sandy;
	h += (texture(g_noise, p * 0.16).r - 0.5) * 0.5 * h;
	return h;
}

void vertex() {
	vec2 p = VERTEX.xz;
	float skip, fresh;
	const float e = 0.375;
	float h = height(p, fresh);
	float hx = height(p + vec2(e, 0.0), skip), hz = height(p + vec2(0.0, e), skip);
	vec3 n = land_normal(p, 0.0);
	n = normalize(n / n.y - vec3((hx - h) / e, 0.0, (hz - h) / e));
	v_n = n;
	v_fresh = vec2(fresh, h);
	v_pos = vec3(p.x, land_y(p) + h + 0.02, p.y);
	VERTEX = v_pos;
	NORMAL = n;
}

vec2 comb(vec2 q, float length_m, float bent) {
	float a = (dot(q, u_wind) + bent) * TAU / length_m;
	float k = 1.0 - smoothstep(0.7, 2.4, fwidth(a));
	return vec2(cos(a) + 0.55 * cos(2.0 * a + 0.9), sin(a)) * k;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	if (v_fresh.y < 0.035 + 0.0012 * d + (texture(g_noise, p.xz * 0.7).r - 0.5) * 0.05) discard;
	vec3 n = normalize(v_n);
	float big = texture(g_noise, p.xz * 0.0052).g;
	float mid = texture(g_noise, p.xz * 0.043).r;
	float fine = texture(g_noise, p.xz * 0.71).g;
	float turned_up = v_fresh.x;
	float bend_ = 3.4 * texture(g_noise, p.xz * 0.0047).r + 0.95 * texture(g_noise, p.xz * 0.023 + 0.3).g + p.y * 0.12;
	float combed = (0.25 + 0.75 * smoothstep(0.32, 0.62, texture(g_noise, p.xz * 0.027 + 0.6).r)) * (1.0 - turned_up);
	vec2 r1 = comb(p.xz, 0.30, bend_);
	vec2 r2 = comb(p.xz, 2.9, bend_ * 2.2);
	vec3 sand = mix(g_sand_a, g_sand_b, smoothstep(0.15, 0.85, big * 0.55 + mid * 0.45));
	sand = mix(sand, sand * vec3(1.02, 0.80, 0.66), smoothstep(120.0, 420.0, p.x + (big - 0.5) * 260.0) * 0.8);
	sand *= 0.93 + 0.14 * fine;
	sand *= 1.0 + (0.06 * r1.y + 0.045 * r2.y) * combed;
	vec3 push = vec3(u_wind.x, 0.0, u_wind.y) * (r1.x * 0.135 + r2.x * 0.05) * combed;
	// grains sliding down its sides
	vec3 down = normalize(vec3(n.x, 0.0, n.z) + 1e-5);
	vec2 q = vec2(dot(p.xz, vec2(-down.z, down.x)), dot(p.xz, down.xz));
	float run = texture(g_noise, vec2(p.x + p.z, p.x - p.z) * 0.31 - TIME * vec2(0.21, 0.13)).r * 0.55 + texture(g_noise, p.xz * 0.9 + TIME * 0.17).g * 0.45;
	sand *= 1.0 + (run - 0.5) * 0.45 * turned_up - 0.07 * turned_up;
	push += (down * (run - 0.5) * 1.3 + (texture(g_noise, p.xz * 0.38).rgb - 0.5) * vec3(0.7, 0.0, 0.7)) * turned_up;
	vec3 s = normalize(n + push);
	ALBEDO = hushed(sand, p.xz);
	ROUGHNESS = 0.94;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(s, 0.0)).xyz);
	AO = textureLod(g_mask, p.xz / g_land.x + 0.5, 0.0).a;
	AO_LIGHT_AFFECT = 0.0;
	v_irr = sky_light(s);
	v_rad = sky_light(s) * PI * 0.4;
	EMISSION = sand * wave_glow(p) + wave_glow(p) * 0.12;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
