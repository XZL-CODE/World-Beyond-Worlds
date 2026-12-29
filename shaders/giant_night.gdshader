// What walks past the snow globe at night, and the desk it walks on: dark against the dark, so it is drawn by the lantern it carries,
// by the lamp under the great scroll behind it, and by a thin line of sky along its back.
shader_type spatial;
render_mode world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
uniform vec3 u_flame_at;                  // the lantern, where it hangs now
uniform float u_flame = 0.0;              // how bright; 0: nobody is there
uniform float u_reach = 200.0;            // metres at which half its light is left
uniform float u_ground = 0.0;             // how high the desk lies: mist hangs over it
uniform vec3 u_scroll_at;                 // the lamp under the scroll
uniform vec4 u_over;                      // who stands on the desk: x, z, and which way, x z. Under them it is dark
uniform vec2 u_wide = vec2(300.0, 420.0); // half as wide and half as long as they are
instance uniform float i_lamp = 0.0;      // how much a thing glows by itself, where its model says so
instance uniform float i_air = 0.5;       // as in giant.gdshader
instance uniform vec2 i_lost = vec2(1e6, 2e6);
instance uniform float i_rim = 1.0;       // the line of light along the edge; the desk has none
varying vec3 v_pos;
varying vec3 v_n;
varying float v_lit;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_lit = CUSTOM0.y * i_lamp * g_lamps;
}

void fragment() {
	vec3 v = v_pos - CAMERA_POSITION_WORLD;
	vec3 d = normalize(v), n = normalize(v_n);
	vec3 c = COLOR.rgb * COLOR.rgb;
	float night = mix(0.35, 1.0, g_lamps);
	vec3 lit = sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8;
	if (i_rim < 0.5) {
		vec2 q = v_pos.xz - u_over.xy;
		vec2 s = vec2(dot(q, vec2(-u_over.w, u_over.z)), dot(q, u_over.zw)) / u_wide;
		lit *= 1.0 - 0.8 * smoothstep(1.35, 0.55, length(s)) * step(0.001, u_flame);
	}
	vec3 to = u_flame_at - v_pos;
	float r = length(to) / u_reach;
	lit += vec3(1.0, 0.56, 0.24) * u_flame * night * max(dot(n, to) / max(length(to), 1.0) * 0.65 + 0.35, 0.0) / (1.0 + r * r * r * r + r * r);
	lit *= mix(0.55, 1.0, COLOR.a);
	vec3 col = c * lit + c * vec3(1.0, 0.66, 0.36) * v_lit;
	float edge = 1.0 - abs(dot(n, d));
	edge = edge * edge * edge * i_rim * COLOR.a;
	vec3 warm = u_scroll_at - v_pos;
	float far = length(warm) / 620.0;
	col += edge * (sky_light(vec3(0.0, 1.0, 0.0)) * 1.6 * smoothstep(-0.2, 0.8, n.y)
			+ vec3(1.0, 0.58, 0.28) * 0.55 * night * max(dot(n, warm) / max(length(warm), 1.0) + 0.25, 0.0) / (1.0 + far * far));
	ALBEDO = col;
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
	float mist = 0.55 * exp(-max(v_pos.y - u_ground, 0.0) / 130.0) * step(0.5, i_rim);
	FOG = vec4(air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), i_air) * (1.0 - mist));
	float lost = smoothstep(i_lost.x, i_lost.y, length(v));
	if (lost > 0.0) {
		vec4 cl = clouds(d);
		vec3 behind = cl.rgb + cl.a * sky_base(d, 0.25);
		if (d.y < 0.0) behind = haze_col(d) * 0.92;
		ALBEDO = mix(mix(ALBEDO, FOG.rgb, FOG.a), behind, lost);
		FOG = vec4(0.0);
	}
}
