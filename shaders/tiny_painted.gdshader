shader_type spatial;
render_mode cull_back, world_vertex_coords, ambient_light_disabled, specular_disabled;
// Inkcloud Heights made small: brush and pigment, standing in mist that is the paper itself. Vertex colour: ways, green, openness (square roots).
#include "lib/scroll.gdshaderinc"
uniform float u_radius = 0.6;
uniform vec2 u_real = vec2(1000.0, 800.0);       // metres of the real world to one of these: along the ground, upwards
instance uniform float i_glow = 0.35;            // its own daylight, as in tiny.gdshader

const vec3 PAINTER = vec3(-0.52, 0.42, 0.74);    // where the light came from when it was painted

varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_real;

void vertex() {
	mat3 back = transpose(mat3(MODEL_MATRIX));
	v_pos = VERTEX;
	v_n = back * NORMAL;
	v_real = back * (VERTEX - MODEL_MATRIX[3].xyz) * u_real.xyx;
}

void fragment() {
	vec3 p = v_real;
	vec3 n = normalize(v_n);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	vec2 s = p.xz / (u_real.x * u_radius);
	vec3 known = COLOR.rgb * COLOR.rgb;
	float mid = texture(g_noise, p.xz * 0.0071 + p.y * 0.0093).r;
	float steep = smoothstep(0.86, 0.45, n.y);
	float away = smoothstep(0.62, -0.30, dot(n, PAINTER));
	// the mist they stand in: bare paper, drifting slowly
	float drift = texture(g_noise, p.xz * 0.0031 + vec2(TIME * 0.0016, 0.0)).g * 0.7 + texture(g_noise, p.xz * 0.0117 - vec2(TIME * 0.0011, 0.0)).b * 0.3;
	float clear = smoothstep(2.0, 64.0, p.y + (drift - 0.5) * 78.0);

	float want = sat(away * 0.62 + (0.75 - known.b) * 0.40 + 0.34) * mix(0.45, 1.0, steep);
	vec4 b = brushed(p, n, distance(CAMERA_POSITION_WORLD, v_pos) * u_real.x * 0.30);
	float cut = smoothstep(0.42, 0.62, texture(g_noise, p.xz * 0.011 + p.y * 0.004).g + 0.10);
	float strokes = laid(mix(b.r, b.g, cut), sat(want * 1.15 + 0.22 * steep), b.a) * mix(0.55, 0.95, want);
	strokes = max(strokes, laid(b.b, sat((want - 0.12) * 0.8 + 0.22 * smoothstep(0.5, 0.8, n.y)), b.a) * 0.85);
	float wash = ink_wash(away * 0.50 + (0.75 - known.b) * 0.4 + 0.05, vec2(dot(p.xz, vec2(0.77, 0.64)) + 0.12 * p.y, dot(p.xz, vec2(-0.32, 0.38)) - p.y) * 0.5, 0.0);
	// a line of ink where the form turns away from the eye
	float line = smoothstep(0.42, 0.12, abs(dot(normalize(transpose(mat3(MODEL_MATRIX)) * rd), n))) * steep * smoothstep(0.30, 0.55, texture(g_noise, p.xz * 0.02 + p.y * 0.013).r);

	vec3 pigment = mix(OCHRE, MALACHITE, smoothstep(10.0, 62.0, p.y + (mid - 0.5) * 60.0));
	pigment = mix(pigment, AZURITE, smoothstep(76.0, 150.0, p.y + (mid - 0.5) * 80.0));
	pigment = mix(pigment, MALACHITE * 0.8, smoothstep(0.68, 0.84, n.y) * smoothstep(0.2, 0.5, known.g) * 0.8);
	vec3 paper = sheet(s);
	vec3 c = paper * mix(vec3(1.0), min(pigment * 1.2, vec3(1.0)), 0.92 * clear);
	c = mix(c, INK, min(wash * 0.95, 0.9) * clear);
	c = mix(c, INK, max(strokes, line * 0.9) * smoothstep(0.0, 0.7, clear));
	c = mix(c, paper, smoothstep(0.4, 0.8, known.r) * smoothstep(0.6, 0.8, n.y) * clear);

	n = normalize(mix(vec3(0.0, 1.0, 0.0), n, clear));
	vec3 out_n = mat3(MODEL_MATRIX) * n;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(out_n, 0.0)).xyz);
	v_irr = sky_light(normalize(out_n));
	v_rad = vec3(0.0);
	EMISSION = c * day(s) * mix(1.0, 1.15 - 0.45 * away, clear) * (i_glow / 0.35);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
	v_sun = 1.0;
	v_trans = 0.0;
	BASK
}
WBW_LIGHT
