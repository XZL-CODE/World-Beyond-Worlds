// Northern lights: three folded curtains hanging low in the north, painted on the inside of a far wall.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled, depth_draw_never;
#include "lib/air.gdshaderinc"
uniform float u_strength = 0.0;
varying vec3 v_dir;

void vertex() {
	VERTEX *= 0.6;      // nearer than the shapes beyond the glass, which would cut it off with a straight edge
	v_dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

vec3 curtain(float az, float el, float seed, float foot, float tall) {
	float t = TIME * 0.012;
	// the hem swings and doubles back; where it folds, the light stacks up
	float swing = texture(g_noise, vec2(az * 0.16 + t * 0.5 + seed, seed * 0.37 + t * 0.21)).r - 0.5;
	float hem = foot + swing * 0.30 + 0.06 * sin(az * 5.0 + seed * 9.0 + TIME * 0.09);
	float up = (el - hem) / tall;
	float fold = az + (texture(g_noise, vec2(az * 0.55 - t, seed + t * 0.6)).g - 0.5) * 0.45;
	float ray = texture(g_noise, vec2(fold * 2.6 + seed, 0.13 + up * 0.035 + t)).r * 0.55 + texture(g_noise, vec2(fold * 8.0 - t * 3.0, 0.71 + up * 0.05)).g * 0.45;
	ray = smoothstep(0.30, 0.78, ray);
	float on = smoothstep(0.30, 0.62, texture(g_noise, vec2(az * 0.11 - t * 0.7, seed * 0.71)).g);
	float body = smoothstep(-0.03, 0.05, up) * exp(-max(up, 0.0) * mix(4.2, 1.7, ray));
	vec3 c = mix(vec3(0.10, 0.95, 0.52), vec3(0.12, 0.62, 0.72), smoothstep(0.05, 0.40, up));
	c = mix(c, vec3(0.46, 0.20, 0.82), smoothstep(0.30, 0.85, up));
	c = mix(vec3(0.72, 0.38, 0.62), c, smoothstep(-0.02, 0.05, up));
	return c * body * (0.22 + 0.95 * ray) * on;
}

void fragment() {
	vec3 d = normalize(v_dir);
	float az = atan(d.x, -d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec3 c = curtain(az, el, 0.13, 0.27, 0.34) + 0.75 * curtain(az, el, 0.57, 0.40, 0.42) + 0.6 * curtain(az, el, 0.83, 0.19, 0.24);
	c *= smoothstep(1.75, 1.0, abs(az)) * smoothstep(1.25, 0.8, el);
	ALBEDO = c * u_strength * mix(0.25, 1.0, clouds(d).a);
}
