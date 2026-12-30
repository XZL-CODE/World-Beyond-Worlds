// Crabs on the sand. They keep their distance: how far a crab has run is worked out from where the traveller stands now, and its
// legs move by exactly that much. Come too fast and it is gone into the sand. Own numbers: look, size, chance, chance.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "life.gdshaderinc"

void vertex() {
	LIFE_START
	const float ROOM = 5.0;
	float t = g_time;
	vec2 p = home.xz;
	// a short walk of its own, sideways, with rests
	float q = t * 0.16 + own.w * 20.0;
	float yaw = own.x * TAU;
	vec2 right = vec2(cos(yaw), -sin(yaw));
	float stroll = mix(hash12(vec2(floor(q), own.z)), hash12(vec2(floor(q) + 1.0, own.z)), smoothstep(0.0, 0.22, fract(q)));
	p += right * (stroll - 0.5) * 1.8;
	vec2 off = p - g_feet.xz;
	float d = length(off);
	float run = max(ROOM - d, 0.0) * smoothstep(3.0, 1.0, abs(home.y - g_feet.y));
	vec2 dir = off / max(d, 0.05);
	p += dir * run;
	float hide = smoothstep(1.4, 0.4, d);
	if (run > 0.01) {
		// it runs sideways
		float want = atan(-dir.y, dir.x);
		yaw = mix(yaw, want, smoothstep(0.0, 0.5, run));
	}
	float y = land_y(p);
	float steps = (run + stroll * 1.8) * 46.0;
	if (part == 4.0) {
		float ph = steps + CUSTOM0.z * TAU * 2.0;
		v.y += 0.012 * far * max(sin(ph), 0.0);
		v.x += side * 0.010 * far * cos(ph);
	}
	if (part == 3.0) v.y += 0.010 * smoothstep(-0.04, -0.09, v.z) * (0.5 + 0.5 * sin(t * 1.4 + own.z * 30.0)) * step(run, 0.02);
	vec3 up = land_normal(p, 1.0);
	mat3 m = facing(normalize(cross(up, vec3(cos(yaw), 0.0, -sin(yaw)))), up);
	float s = u_size * (0.7 + 0.6 * own.y) * is_out(own.z) * step(g_sky.w - 0.25, y);
	LIFE_END(vec3(p.x, y - hide * 0.10, p.y), m, s)
}

void fragment() {
	vec3 c = v_c;
	LIFE_FRAGMENT(0.8, v_aux.y * 0.8 + 0.15)
}
WBW_LIGHT
