// Rising air: thin curved strokes that climb and slow down, petals carried up among them, and soft clouds of mist about the foot.
// Strokes: UV = along 0..1, side -1..1. Petals: UV2.x = 1, UV = corner. Clouds: UV2.x = 2, UV = corner. COLOR = four random numbers.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_time;
instance uniform vec4 i_air = vec4(3.0, 24.0, 1.0, 1.0);    // radius, height, how much of it blows 0..1, pace
instance uniform vec4 i_tint : source_color = vec4(0.93, 0.90, 0.84, 1.0);
instance uniform float i_dust = 0.0;                         // 1: the air is full of sand. It has the sand's colour, and its lines are for near by
varying vec2 v_uv;
varying float v_show;
varying flat float v_kind;
varying vec3 v_at;
varying float v_side;

// s: 0 at the foot, 1 at the top
vec3 path(float s, vec4 r) {
	float up = 1.0 - pow(1.0 - clamp(s, 0.0, 1.0), 1.6);
	float a = r.y * 6.2832 + up * (4.2 + r.w * 4.0) + g_time * 0.12;
	float wide = (0.28 + 0.66 * sqrt(r.z)) * mix(1.12, 0.86, smoothstep(0.0, 0.25, up)) * (1.0 + 0.22 * up);
	wide += 0.05 * sin(up * 19.0 + r.x * 40.0);
	return vec3(cos(a) * wide * i_air.x, up * i_air.y, sin(a) * wide * i_air.x);
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec4 r = COLOR;
	v_kind = UV2.x;
	v_uv = UV;
	float pace = i_air.w * (0.10 + 0.07 * r.x);
	if (v_kind < 0.5) {
		float len = 0.07 + 0.13 * r.w;
		float head = fract(r.x * 7.0 + g_time * pace) * (1.0 + len) - len;
		float s = head + UV.x * len;
		vec3 a = foot + path(s, r);
		vec3 b = foot + path(s + 0.012, r);
		vec3 see = CAMERA_POSITION_WORLD - a;
		float d = length(see);
		vec3 side = normalize(cross(b - a + vec3(0.0, 1e-4, 0.0), see));
		float width = (0.010 + 0.022 * r.z * r.y) * (1.0 + d * 0.035);
		VERTEX = a + side * UV.y * width;
		v_show = step(0.0, s) * step(s, 1.0) * smoothstep(0.0, 0.05, s) * smoothstep(1.0, 0.45, s) * (0.45 + 0.55 * r.w);
		v_show *= 1.0 - i_dust * smoothstep(18.0, 60.0, d);
		v_side = UV.y;
	} else if (v_kind > 1.5) {
		float s = fract(r.x + g_time * i_air.w * 0.028);
		float a = r.y * 6.2832 + g_time * 0.3 * (r.z - 0.5);
		vec3 c = foot + vec3(cos(a) * r.z * 0.5 * i_air.x, (0.03 + 0.72 * s) * i_air.y, sin(a) * r.z * 0.5 * i_air.x);
		vec3 see = CAMERA_POSITION_WORLD - c;
		float d = max(length(see), 0.01);
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), see) + vec3(1e-4, 0.0, 0.0));
		vec3 y = normalize(cross(see, x));
		float size = i_air.x * (0.70 + 0.45 * r.w) * (0.75 + 0.55 * s) * step(5.0, d);      // none in front of the eye
		VERTEX = c + (x * UV.x + y * UV.y * 1.3) * size;
		v_show = smoothstep(0.0, 0.14, s) * smoothstep(1.0, 0.30, s) * smoothstep(5.0, 12.0, d);
		v_side = r.w;
	} else {
		float s = fract(r.x * 5.0 + g_time * pace * 0.62);
		vec3 a = foot + path(s, vec4(r.x, r.y, r.z, r.w));
		float t = g_time * (1.4 + 2.0 * r.w) + r.z * 40.0;
		vec3 x = normalize(vec3(cos(t), 0.5 * sin(t * 1.3), sin(t)));
		vec3 y = normalize(cross(x, vec3(sin(t * 0.6), 0.8, cos(t * 0.8))));
		float size = (0.055 + 0.05 * r.y) * (1.0 + 0.012 * distance(a, CAMERA_POSITION_WORLD));
		VERTEX = a + (x * UV.x + y * UV.y * 0.62) * size;
		v_show = smoothstep(0.0, 0.04, s) * smoothstep(1.0, 0.8, s);
		v_side = abs(dot(normalize(cross(x, y)), normalize(g_sun_dir)));
	}
	v_show *= i_air.z;
	v_at = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 light = sky_light(vec3(0.0, 1.0, 0.0)) * PI;
	vec3 air = mix(vec3(1.0, 0.99, 0.96), i_tint.rgb, i_dust);
	if (v_kind < 0.5) {
		float line = 1.0 - v_side * v_side;
		float taper = pow(max(sin(v_uv.x * PI), 0.0), 0.8);
		ALBEDO = air * (light * 0.75 + g_sun_col * 0.10 + g_glow * 0.3) + 0.02;
		ALPHA = line * taper * v_show * 0.62;
	} else if (v_kind > 1.5) {
		float r2 = dot(v_uv, v_uv);
		float n = texture(g_noise, v_uv * vec2(0.17, 0.08) + vec2(v_side * 7.0, v_side * 3.0 + g_time * 0.010)).r * 0.62 + texture(g_noise, v_uv * vec2(0.45, 0.19) + vec2(v_side * 3.0, g_time * 0.026)).g * 0.38;
		float body = smoothstep(1.0, 0.15, r2) * smoothstep(0.34, 0.74, n + 0.22 * (1.0 - r2));
		ALBEDO = air * (light * 0.66 + g_sun_col * 0.09 + g_glow * 0.28) + 0.01;
		ALPHA = body * v_show * 0.36;
	} else {
		vec2 p = v_uv;
		float petal = 1.0 - length(vec2(p.x * 0.95, p.y * (1.05 + 0.5 * p.x)));
		petal -= 0.35 * smoothstep(0.22, 0.0, abs(p.y)) * smoothstep(0.65, 1.0, p.x);
		ALBEDO = i_tint.rgb * (light * 0.62 + g_sun_col * 0.22 * (0.4 + v_side)) * (0.82 + 0.18 * smoothstep(-1.0, 0.6, p.x));
		ALPHA = smoothstep(0.0, 0.16, petal) * v_show;
	}
	FOG = haze_at(CAMERA_POSITION_WORLD, v_at, 0.0);
}
