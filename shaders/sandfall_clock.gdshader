// The house of the clock-mender, as one sees it from inside the hourglass that stands before it (worlds/sandfall/clock.gd): lit by the hour in here,
// faint with distance, its face and its windows lit from within, and the clouds of this world drift by in front of it.
shader_type spatial;
render_mode world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
uniform vec4 u_face = vec4(0.0);                          // the middle of the clock's face, and how large it is
uniform vec4 u_out = vec4(0.0, 0.0, 1.0, 1.0);            // where the face looks, and how thick it is
uniform vec3 u_to = vec3(0.0, 0.0, -1.0);                 // where the house is
uniform vec4 u_span = vec4(21000.0, 48000.0, 3080.0, 3230.0);     // metres that way: its near side and its far side, and at what distance they are drawn
uniform vec2 u_melt = vec2(-900.0, 1500.0);               // metres up: nothing of it, all of it
varying vec3 v_pos;
varying vec3 v_true;
varying vec3 v_n;
varying float v_glow;

void vertex() {
	v_true = VERTEX;
	// Nothing can be drawn so far away. So every point comes nearer on its line from the eye, and what is flat stays flat: 1 / z is stretched, not z
	vec3 to = VERTEX - CAMERA_POSITION_WORLD;
	float z = max(dot(to, u_to), 1.0);
	float b = (1.0 / u_span.z - 1.0 / u_span.w) / (1.0 / u_span.x - 1.0 / u_span.y);
	float a = 1.0 / u_span.z - b / u_span.x;
	VERTEX = CAMERA_POSITION_WORLD + to / (a * z + b);
	v_pos = VERTEX;
	v_n = NORMAL;
	v_glow = CUSTOM0.y;
}

void fragment() {
	vec3 d = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(v_n);
	float bright = 0.24 + 0.95 * luma(g_horizon);
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 lit = c * (sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8) * mix(0.5, 1.0, COLOR.a);
	lit += c * mix(vec3(1.0, 0.44, 0.12), vec3(1.0, 0.66, 0.31), max(-dot(n, d), 0.0)) * v_glow * (bright * 2.0 + 0.35 * luma(g_horizon));
	vec3 q = v_true - u_face.xyz;
	float face = smoothstep(u_face.w * 1.02, u_face.w * 0.98, length(q)) * step(abs(dot(q, u_out.xyz)), u_out.w) * smoothstep(0.06, 0.12, v_glow);
	lit = mix(lit, c * vec3(1.0, 0.90, 0.70) * bright * 1.5, face);
	lit = mix(vec3(luma(lit)), lit, 0.88);
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
	lit = mix(lit, air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), 0.42 - 0.18 * face));
	float drift = textureLod(g_noise, vec2(atan(d.x, d.z) * 1.2, d.y * 2.5) + TIME * vec2(0.0012, 0.0004), 0.0).r - 0.5;
	float seen = smoothstep(u_melt.x, u_melt.y, v_true.y + drift * (u_melt.y - u_melt.x) * 0.9);
	vec4 cl = mix(clouds(d), vec4(0.0, 0.0, 0.0, 1.0), smoothstep(0.0, -0.015, d.y));
	vec3 sky = mix(sky_base(d, 0.25), haze_col(d) * 0.92, smoothstep(0.0, -0.05, d.y));
	ALBEDO = cl.rgb + cl.a * mix(sky, lit, seen);
	FOG = vec4(0.0);
}
