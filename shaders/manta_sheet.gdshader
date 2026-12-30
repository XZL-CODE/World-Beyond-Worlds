// Sand that leaves the wings. Two long sheets thrown up from the tips while it swims, each grain on its own arc, so that together they
// curl over; and thin threads that fall from the hind edge while it flies.
// UV: how long ago (0 now, 1 longest), across the sheet. UV2.x: 0 right, 1 left, 2 the threads.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
#include "lib/air.gdshaderinc"
#include "lib/land.gdshaderinc"
#include "manta_bend.gdshaderinc"
#include "manta_track.gdshaderinc"
uniform float u_clock = 0.0;       // metres swum, so that the grain of a sheet stays with it
varying vec3 v_pos;
varying vec3 v_what;               // strength, age in seconds, how high above the ground
varying flat float v_kind;
varying float v_born;

float rear(float x) {              // the hind edge, as in tools/bake/manta.py
	return x < 1.0 ? 5.0 + 0.7 * x : (x < 3.0 ? mix(5.7, 3.6, smoothstep(1.0, 3.0, x)) : mix(3.6, 2.5, smoothstep(3.0, 7.0, x)) + 1.6 * smoothstep(8.0, 12.0, x));
}

void vertex() {
	float k = UV.x * float(KEPT - 1);
	int i = min(int(k), KEPT - 2);
	float f = fract(k);
	if (k >= float(KEPT - 1)) f = 1.0;
	vec4 here = mix(u_track[i], u_track[i + 1], f);
	vec4 q0 = u_turn[i], q1 = u_turn[i + 1];
	vec4 q = normalize(mix(q0, dot(q0, q1) < 0.0 ? -q1 : q1, f));
	vec4 did = mix(u_did[i], u_did[i + 1], f);
	float age = here.w;
	v_kind = UV2.x;
	v_born = u_clock - age;
	vec3 p;
	float much;
	if (UV2.x < 1.5) {
		float side = UV2.x < 0.5 ? 1.0 : -1.0;
		float own = texture(g_noise, vec2(v_born * 0.23, side * 0.3)).r;
		much = did.z;
		vec3 from = here.xyz + turned(q, vec3(side * (10.6 - 0.8 * UV.y), 0.0, 2.6 - 4.4 * UV.y));
		from.y = land_y(from.xz) + 0.05;
		vec3 aside = turned(q, vec3(side, 0.0, 0.0));
		aside = normalize(vec3(aside.x, 0.0, aside.z));
		float v = UV.y;
		vec2 go = vec2(1.6 + 3.8 * v * (1.0 - 0.35 * v), 0.4 + 5.4 * pow(max(v, 0.0), 0.8)) * mix(0.55, 1.0, much) * (0.72 + 0.62 * own);
		p = from + aside * go.x * (1.0 - exp(-age * 0.9)) / 0.9 + vec3(0.0, go.y * age - 2.7 * age * age, 0.0);
		// the lip rolls over outward
		float ang = v * (1.0 + 2.6 * age);
		p += aside * 0.55 * v * sin(ang) + vec3(0.0, 0.40 * v * (cos(ang) - 1.0), 0.0);
	} else {
		much = did.w;
		float x = (UV.y * 2.0 - 1.0) * 11.7;
		vec3 local = wing(vec3(x, 0.0, rear(abs(x)) - 0.12), vec4(did.xy, 0.03, 0.04), 0.0);
		float own = texture(g_noise, vec2(UV.y * 3.1, v_born * 0.05)).g;
		p = here.xyz + turned(q, local);
		p.y -= (0.5 + 1.5 * own) * age + 0.5 * 1.7 * age * age;
		p.xz += (texture(g_noise, vec2(UV.y * 2.0, v_born * 0.09)).rg - 0.5) * 2.2 * age;
	}
	float over = p.y - land_y(p.xz);
	p.y += max(0.04 - over, 0.0);
	v_what = vec3(much, age, over);
	v_pos = p;
	VERTEX = p;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float d = distance(CAMERA_POSITION_WORLD, v_pos);
	float age = v_what.y;
	float a;
	float body;
	if (v_kind < 1.5) {
		vec2 g = vec2(v_born, UV.y + v_kind * 7.0);
		float n1 = texture(g_noise, g * vec2(0.42, 0.36)).r;
		float n2 = texture(g_noise, g * vec2(1.9, 0.62) + 0.4).g;
		float n3 = texture(g_noise, g * vec2(5.3, 1.7)).b;
		body = n1 * 0.45 + n2 * 0.35 + n3 * 0.20;
		float torn = 0.16 + 0.34 * smoothstep(0.2, 2.2, age) + 0.20 * smoothstep(0.55, 1.0, UV.y);
		a = smoothstep(torn, torn + 0.26, body) * smoothstep(1.02, 0.80, UV.y) * smoothstep(0.0, 0.06, UV.y);
		a *= smoothstep(0.0, 0.10, age) * smoothstep(2.6, 1.3, age) * smoothstep(-0.25, 0.35, v_what.z) * smoothstep(0.02, 0.5, v_what.x) * 0.92;
	} else {
		float own = texture(g_noise, vec2(UV.y * 8.7, 0.5 + v_born * 0.012)).r;
		float line_ = texture(g_noise, vec2(UV.y * 27.0, v_born * 0.03)).g * 0.65 + texture(g_noise, vec2(UV.y * 61.0, v_born * 0.35)).r * 0.35;
		body = line_;
		float few = mix(0.72, 0.42, v_what.x);
		a = smoothstep(few, few + 0.16, line_ * 0.62 + own * 0.38) * exp(-age * 1.05) * smoothstep(2.6, 1.6, age) * smoothstep(0.02, 0.3, v_what.x) * 0.8;
		a *= smoothstep(0.0, 0.3, v_what.z);
	}
	a *= smoothstep(1.0, 5.0, d);
	if (a < 0.004) discard;
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float through = pow(sat(dot(rd, g_sun_dir)), 4.0);
	vec3 grain = mix(g_sand_a, g_sand_b, 0.4 + 0.6 * body) * vec3(1.12, 1.10, 1.08);
	vec3 light = sky_light(vec3(0.0, 0.8, 0.0)) + g_sun_col / PI * far_sun(v_pos) * (0.30 + 0.75 * smoothstep(0.25, 0.75, body) * (0.5 + 0.5 * g_sun_dir.y) + through * 1.1);
	ALBEDO = hushed(grain, v_pos.xz) * light;
	ALPHA = a;
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
