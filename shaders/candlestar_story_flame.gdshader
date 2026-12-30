shader_type spatial;
// the great candle flame seen from close by; the same drawing as flame() in candlestar_heaven.gdshaderinc, on a sheet that turns to the eye
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform sampler2D g_noise : repeat_enable, filter_linear_mipmap;
uniform float u_half = 62.0;             // half its height in metres
uniform float u_show = 0.0;
uniform float u_lean = 0.2;
const float ROOM = 2.6;                  // the sheet is this many times as wide and high, for the glow round it

varying vec2 v_at;

void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - mid;
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), to) + vec3(1e-4, 0.0, 0.0));
	vec3 y = normalize(cross(to, x));
	y = normalize(mix(y, vec3(0.0, 1.0, 0.0), 0.6));
	v_at = VERTEX.xy * ROOM;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(mid + (x * v_at.x + y * v_at.y) * u_half, 1.0)).xyz;
}

void fragment() {
	vec2 q = v_at;
	float t = q.y * 0.5 + 0.5;
	float up = clamp(t, 0.0, 1.0);
	float edge = smoothstep(ROOM, ROOM * 0.55, length(q));
	q.x += u_lean * up * up + 0.07 * up * sin(TIME * 0.61 + up * 2.6) + 0.10 * up * up * (texture(g_noise, vec2(TIME * 0.017, up * 0.21 - TIME * 0.045)).r - 0.5);
	float curl = texture(g_noise, vec2(q.x * 0.42 + 0.3, up * 0.55 - TIME * 0.060)).r - 0.5;
	float fine = texture(g_noise, vec2(q.x * 1.7, up * 1.6 - TIME * 0.15)).g - 0.5;
	float w = 0.70 * sqrt(max(t, 0.0)) * pow(max(1.0 - t, 0.0), 0.92) + 1e-4;
	float in_ = 1.0 - abs(q.x) / w + (curl * 0.34 + fine * 0.12) * up;
	float body = smoothstep(0.0, 0.34, in_) * smoothstep(0.0, 0.10, t) * step(t, 1.0);
	float heart = smoothstep(0.18, 0.95, in_ + curl * 0.3) * smoothstep(0.10, 0.42, t) * smoothstep(1.0, 0.62, t);
	vec3 c = mix(vec3(1.0, 0.36, 0.075), vec3(1.0, 0.70, 0.28), smoothstep(0.35, 1.0, body));
	c = mix(c, vec3(1.0, 0.90, 0.66), heart) * (0.62 + 1.1 * heart);
	c *= 0.90 + 0.35 * smoothstep(-0.2, 0.3, curl + fine * 0.5);
	c = mix(vec3(0.16, 0.20, 0.42), c, smoothstep(0.03, 0.30, t));
	float near = length(vec2(q.x, (q.y + 0.12) * 0.62));
	vec3 halo = vec3(1.0, 0.50, 0.19) * (exp(-near * 1.9) * 0.62 + exp(-near * 0.62) * 0.13) * edge;
	float cover = body * smoothstep(0.02, 0.4, t);
	ALBEDO = (c * body * 1.5 + halo * (1.0 - body)) * u_show;
	ALPHA = cover * u_show * 0.96;
}
