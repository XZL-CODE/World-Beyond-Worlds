// A brush stroke in the air that one can run on: wet and shining at its tip, streaked where the hairs ran dry, flaking away behind.
// UV.x: metres along it, UV.y: -1..1 across. UV2.x: 0 above, 1 below; UV2.y: its length.
shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, shadows_disabled, depth_draw_opaque, fog_disabled;
#include "lib/air.gdshaderinc"

uniform float u_head = 0.0;      // how far it is painted
uniform float u_tail = -20.0;    // up to here it has dried
uniform float u_set = 0.0;       // 1: it stays for good, and has its colour
uniform float u_seed = 0.0;
uniform vec4 u_lifts = vec4(-1.0);   // two places where the brush was lifted: from, to
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	float s = UV.x;
	float behind = max(u_tail - s, 0.0) * (1.0 - u_set);
	float ahead = u_head - s;
	// the tip is thick with ink, and trembles
	float bead = exp(-pow(abs((ahead - 0.9) / 1.0), 2.0)) * (1.0 - u_set);
	VERTEX.y += (bead * 0.16 + 0.025 * sin(TIME * 9.0 + s * 2.0) * smoothstep(5.0, 0.0, ahead) * (1.0 - u_set)) * (1.0 - 2.0 * UV2.x) * (1.0 - UV.y * UV.y);
	// what has dried curls, breaks and falls
	float k = texture(g_noise, vec2(s * 0.13 + u_seed, UV.y * 0.3)).r;
	VERTEX.y -= behind * behind * (0.03 + 0.09 * k);
	VERTEX += NORMAL * behind * 0.16 * sin(UV.y * 3.0 + s);
	v_pos = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	float s = UV.x;
	float a = UV.y;
	float ahead = u_head - s;
	vec2 hair = vec2(a * 0.42 + u_seed, s * 0.011);
	float run = texture(g_noise, hair).r * 0.6 + texture(g_noise, hair * vec2(3.1, 2.3) + 0.37).g * 0.4;
	float grain = texture(g_noise, vec2(a * 0.31, s * 0.17) + u_seed).b;
	// the front is round and frayed
	if (ahead < 0.95 * a * a + 0.5 * (run - 0.5)) discard;
	float lift = -1.0;
	for (int i = 0; i < 2; i++) {
		vec2 g = i == 0 ? u_lifts.xy : u_lifts.zw;
		if (g.x > 0.0) lift = max(lift, min(s - g.x - 0.55 * run, g.y - s - 0.55 * grain));
	}
	// what stays has closed there, thin and streaky
	if (lift > 2.4 * u_set) discard;
	float wet = smoothstep(11.0, 0.0, ahead) * (1.0 - u_set);
	float old = clamp((s - u_tail) / 9.0, 0.0, 1.0);
	float dry = mix(1.0 - old, 0.30, u_set) + 0.55 * smoothstep(5.0, 0.0, UV2.y - s) + 0.45 * smoothstep(-2.4, 0.0, lift) * (1.0 - 0.35 * u_set);
	dry *= 1.0 - 0.9 * wet;
	// streaks where the hairs left the paper, first at the sides
	float side = pow(abs(a), 5.0);
	float cover = run + 0.30 * (1.0 - side) - 0.50 * side * (0.35 + grain) - 0.34 * dry * smoothstep(0.30, 0.95, abs(a) + 0.35 * grain);
	if (cover < 0.40) discard;
	float gone = (u_tail - s) / 6.5 * (1.0 - u_set);
	if (gone > 0.0 && grain * 0.8 + run * 0.35 < gone + 0.18) discard;

	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(v_pos - eye);
	vec3 n = normalize(v_n) * (FRONT_FACING ? 1.0 : -1.0);
	n = normalize(n + (texture(g_noise, vec2(a * 0.9, s * 0.05)).rgb - 0.5) * vec3(0.5, 0.0, 0.5) * (0.35 + 0.5 * wet));
	float day = luma(sky_light(vec3(0.0, 1.0, 0.0))) * PI;
	vec3 ink = mix(vec3(0.012, 0.013, 0.017), vec3(0.085, 0.088, 0.098), clamp(dry * (0.35 + run) + 0.25 * side, 0.0, 1.0));
	// once it stays it takes the blue and green of a painted mountain at its edges
	ink = mix(ink, mix(vec3(0.030, 0.135, 0.120), vec3(0.030, 0.085, 0.190), smoothstep(0.35, 0.65, grain)), u_set * smoothstep(0.35, 0.75, abs(a) + 0.35 * (run - 0.5)) * 0.8);
	vec3 c = ink * (0.35 + day);
	vec3 r = reflect(look, n);
	float gleam = pow(1.0 - clamp(-dot(look, n), 0.0, 1.0), 3.0);
	c += sky_light(vec3(r.x, abs(r.y), r.z)) * PI * (0.05 + 0.75 * gleam) * (0.12 + 0.88 * wet) * 0.55;
	c += vec3(1.0, 0.95, 0.86) * day * pow(max(dot(r, g_sun_dir), 0.0), 90.0) * wet * 1.6;
	c += vec3(0.75, 0.72, 0.66) * day * 0.16 * exp(-ahead * ahead * 5.0) * wet;
	vec4 air = haze_at(eye, v_pos, 0.0);
	ALBEDO = mix(c, air.rgb, air.a);
}
