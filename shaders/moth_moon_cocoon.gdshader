// The cocoon in the plum tree: spun silk that glows from inside and gives way along one side.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#include "moth_moon.gdshaderinc"
uniform float u_light = 0.0;     // how much light is in it
uniform float u_slit = 0.0;      // how far it stands open, 0..1
uniform vec2 u_side = vec2(0.0, -1.0);   // which side opens
varying vec3 v_rest;

float round_it(vec2 p) {
	vec2 q = normalize(p + 1e-5);
	return atan(q.x * u_side.y - q.y * u_side.x, dot(q, u_side));
}

void vertex() {
	v_aux = CUSTOM0;
	v_rest = VERTEX;
	vec3 p = VERTEX;
	float a = round_it(p.xz);
	float high = smoothstep(-0.35, -1.0, p.y) * smoothstep(-3.0, -2.35, p.y);
	// the lips of the cut curl outward
	float lip = exp(-abs(a) * 1.5) * high * u_slit;
	vec2 across = vec2(u_side.y, -u_side.x);
	p.xz += (u_side * 0.16 + across * sign(a) * 0.42) * lip;
	p.xz *= 1.0 + 0.02 * u_light * sin(TIME * 2.3 + p.y * 2.0);
	VERTEX = p;
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	float d = distance(eye, v_pos);
	vec3 rd = (v_pos - eye) / d;
	vec3 n = normalize(v_n);
	float a = round_it(v_rest.xz);
	float y = v_rest.y;
	float high = smoothstep(-0.45, -1.1, y) * smoothstep(-2.95, -2.2, y);
	float torn = texture(g_noise, vec2(y * 0.55, 0.3)).r - 0.5 + 0.5 * (texture(g_noise, vec2(y * 2.3, 0.7)).r - 0.5);
	float gap = abs(a + torn * 0.30) - high * 0.62 * u_slit;
	if (u_slit > 0.01 && gap < 0.0) discard;
	// threads laid round it both ways
	vec2 uv = vec2(a, y);
	float th = texture(g_noise, vec2(uv.x * 0.35 + uv.y * 0.32, uv.y * 3.1 - uv.x * 0.55)).r;
	float th2 = texture(g_noise, vec2(uv.x * 0.30 - uv.y * 0.26, uv.y * 3.7 + uv.x * 0.70)).g;
	float thread = smoothstep(0.42, 0.72, max(th, th2));
	Skin s;
	s.c = COLOR.rgb * COLOR.rgb * (0.62 + 0.5 * thread);
	s.ao = COLOR.a;
	s.rough = 0.7;
	s.trans = 0.6;
	n = normalize(n + (th - th2) * 0.35 * vec3(n.z, 0.6, -n.x));
	bool inside = !FRONT_FACING;
	if (inside) n = -n;
	vec3 pale = mix(vec3(1.0, 0.90, 0.70), vec3(0.80, 0.92, 1.0), 0.45);
	float heart = exp(-pow(abs((y + 1.75) / 0.85), 2.0));
	float through = mix(1.0, 0.42, thread) * (0.35 + 0.65 * pow(abs(dot(n, rd)), 1.5));
	s.glow = pale * u_light * (inside ? 0.85 : 0.34 * through) * (0.25 + heart) * (1.0 - v_aux.x * 0.8);
	s.glow += pale * u_light * 0.8 * smoothstep(0.10, 0.0, gap) * high * step(0.01, u_slit);
	MOTH_LIGHT_UP(s, n, 0.3)
	BASK
}
WBW_LIGHT
