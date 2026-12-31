shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, ambient_light_disabled, specular_disabled;
// A ribbon hung on a row of moving points (see core/player/scarf.gd). UV: across -0.5..0.5, along 0..1.
#include "figure.gdshaderinc"
const int N = 12;
uniform vec3 u_pts[12];               // in the world
// What puts a large picture together from small ones asks where everything was a picture ago, and runs vertex() once more with the
// transform of then. These points come with no transform: its first number says which ones are meant. Else the ends dissolve into grains.
uniform vec3 u_was[12];
uniform float u_beat = 1.0;
uniform vec3 u_side = vec3(1.0, 0.0, 0.0);
uniform vec4 u_size = vec4(0.12, 1.0, 0.0, 0.5); // width, length, phase, how lively
uniform vec3 u_color : source_color = vec3(0.78, 0.2, 0.12);
uniform float u_threads = 0.0;                   // golden threads, one for each gift of a world; the last one may be half woven
varying vec3 v_pos;
varying vec3 v_n;

vec3 at(int i, bool then) {
	return then ? u_was[i] : u_pts[i];
}

vec3 on_line(float t, bool then) {
	float f = clamp(t, 0.0, 0.9999) * float(N - 1);
	int i = int(f);
	float k = f - float(i);
	vec3 a = at(max(i - 1, 0), then), b = at(i, then), c = at(i + 1, then), d = at(min(i + 2, N - 1), then);
	return 0.5 * (2.0 * b + (c - a) * k + (2.0 * a - 5.0 * b + 4.0 * c - d) * k * k + (3.0 * b - a - 3.0 * c + d) * k * k * k);
}

vec3 place(vec2 q, bool then, out vec3 side, out vec3 along) {
	vec3 p = on_line(q.y, then);
	along = normalize(on_line(q.y + 0.03, then) - on_line(q.y - 0.03, then) + vec3(0.0, -1e-4, 0.0));
	side = normalize(u_side - along * dot(u_side, along) + vec3(1e-4));
	float turn = (sin(q.y * 4.2 - TIME * 3.1 + u_size.z) * 0.75 + 0.35 * sin(q.y * 9.0 - TIME * 5.3)) * smoothstep(0.05, 0.6, q.y) * u_size.w;
	vec3 up = cross(side, along);
	side = side * cos(turn) + up * sin(turn);
	float wide = u_size.x * mix(0.62, 1.0, smoothstep(0.0, 0.35, q.y));
	return p + side * q.x * wide + cross(side, along) * (0.25 - q.x * q.x) * wide * 0.5;
}

void vertex() {
	vec3 s;
	vec3 a;
	vec3 p = place(UV, abs(MODEL_MATRIX[0][0] - u_beat) > 0.005, s, a);
	v_n = normalize(cross(s, a) - s * UV.x * 1.0);
	v_pos = p;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(v_n, 0.0)).xyz;
}

void fragment() {
	vec3 p = v_pos;
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, p);
	vec3 rd = (p - eye) / d;
	vec3 n = normalize(v_n);
	if (dot(n, rd) > 0.0) n = -n;
	vec2 uv = UV * u_size.xy;
	vec3 c = u_color;
	// two woven lines and a short fringe at the end
	float to_end = (1.0 - UV.y) * u_size.y;
	float line = smoothstep(0.006, 0.003, abs(to_end - 0.085)) + smoothstep(0.004, 0.002, abs(to_end - 0.066));
	c = mix(c, vec3(0.72, 0.62, 0.44), line * 0.75);
	float row = (to_end - 0.108) / 0.027;
	float nth = floor(row);
	float woven = clamp(u_threads - nth, 0.0, 1.0) * step(0.0, nth);
	float gold = smoothstep(0.0058, 0.0040, abs(fract(row) - 0.5) * 0.027) * step(UV.x + 0.5, woven);
	if (to_end < 0.032 && fract(UV.x * 11.0) > 0.62) discard;
	c *= 0.66 + 0.34 * texture(g_noise, uv * vec2(8.0, 3.0) + u_size.z).r;
	c *= 0.86 + 0.28 * smoothstep(0.5, 0.1, abs(UV.x));
	c = mix(c, vec3(0.86, 0.60, 0.20) * (0.82 + 0.18 * sin(UV.x * 150.0)), gold);
	float hush = hush_at(p.xz) * 0.35;
	c = mix(c, vec3(luma(c)) * vec3(0.50, 0.53, 0.60), hush);
	ALBEDO = c;
	ROUGHNESS = mix(0.9, 0.42, gold);
	SPECULAR = mix(0.4, 0.8, gold);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_irr = sky_light(n) * roofed(p);
	v_rad = sky_light(reflect(rd, n)) * PI * 0.4;
	EMISSION = fuzz(c, n, rd) + c * wave_glow(p) + vec3(0.90, 0.60, 0.22) * gold * 0.10;
	FOG = haze_at(eye, p, 0.0);
	v_sun = far_sun(p);
	v_trans = 0.7;
	BASK
}
WBW_LIGHT
