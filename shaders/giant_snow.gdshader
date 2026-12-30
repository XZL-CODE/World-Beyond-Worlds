// Who and what stands outside the hourglass, in the snow of the next world: like giant.gdshader, but a paper lantern lights them by day too,
// snow lies on their shoulders, and below and above they are lost in the drifting white.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, unshaded, shadows_disabled;
#include "lib/air.gdshaderinc"
instance uniform float i_air = 0.25;                      // how much of the haze lies before them
instance uniform vec4 i_flame = vec4(0.0);                // the lantern that shines on them: where, and how far its light goes; 0: none
instance uniform vec4 i_melt = vec4(-1e6, -1e5, 1e5, 1e6);        // metres up: nothing of them, all of them, all of them, nothing again
instance uniform vec2 i_lost = vec2(1e6, 2e6);            // metres from the eye at which they begin to be lost, and where nothing is left
instance uniform float i_snow = 0.0;                      // how white their shoulders are
instance uniform float i_polish = 0.0;                    // 1: turned and varnished, a post of the hourglass
varying vec3 v_pos;
varying vec3 v_n;
varying float v_glow;

void vertex() {
	v_pos = VERTEX;
	v_n = NORMAL;
	v_glow = CUSTOM0.y;
}

// the sky as sky.gdshader paints it, but for the stars
vec3 behind(vec3 d) {
	vec4 cl = mix(clouds(d), vec4(0.0, 0.0, 0.0, 1.0), smoothstep(0.0, -0.015, d.y));
	return mix(cl.rgb + cl.a * sky_base(d, 0.25), haze_col(d) * 0.92, smoothstep(0.0, -0.05, d.y));
}

void fragment() {
	vec3 v = v_pos - CAMERA_POSITION_WORLD;
	vec3 d = normalize(v);
	vec3 n = normalize(v_n) * (FRONT_FACING ? 1.0 : -1.0);
	float bright = 0.24 + 0.95 * luma(g_horizon);         // a lantern that is to be seen at noon has to outshine it
	vec3 c = COLOR.rgb * COLOR.rgb;
	c = mix(c, vec3(0.78, 0.82, 0.88), i_snow * smoothstep(0.50, 0.85, n.y) * (1.0 - smoothstep(0.0, 0.2, v_glow)));
	vec3 lit = c * (sky_light(n) + g_sun_col / PI * max(dot(n, g_sun_dir), 0.0) * 0.8) * mix(0.6, 1.0, COLOR.a);
	vec3 to = i_flame.xyz - v_pos;
	float r = max(length(to), 1.0);
	float near = i_flame.w / max(sqrt(r * r + i_flame.w * i_flame.w), 1.0);
	lit += c * vec3(1.0, 0.56, 0.24) * near * near * near * max(0.12 + 0.88 * dot(n, to / r), 0.0) * bright * 1.9;
	lit += c * mix(vec3(1.0, 0.44, 0.12), vec3(1.0, 0.66, 0.31), max(-dot(n, d), 0.0)) * v_glow * (bright * 2.0 + 0.35 * luma(g_horizon));
	lit *= mix(0.62, 1.0, max(-dot(n, d), 0.0));          // round, or they would be cut out of paper
	// a varnished post: a side in the light, a side in the dark, and between them one long line of light from top to bottom
	vec2 side = normalize(n.xz + vec2(1e-4, 0.0)), sun = normalize(g_sun_dir.xz + vec2(1e-4, 0.0)), eye = -normalize(d.xz + vec2(1e-4, 0.0));
	float line = dot(side, normalize(sun + eye * 1.2 + vec2(1e-4, 0.0)));
	line = 0.16 * pow(max(line, 0.0), 10.0) + 0.24 * pow(max(line, 0.0), 90.0);
	lit *= mix(1.0, 0.50 + 0.85 * smoothstep(-0.9, 0.9, dot(side, sun)), i_polish);
	lit += (c * 2.2 + 0.05) * (g_sun_col * 0.22 + g_horizon) * line * i_polish;
	lit = mix(vec3(luma(lit)), lit, 0.80);                // air takes colour first
	vec4 air = haze_at(CAMERA_POSITION_WORLD, v_pos, 1.0);
	lit = mix(lit, air.rgb, 1.0 - pow(max(1.0 - air.a, 1e-4), i_air));
	// from high up one would see feet that stand on nothing
	float low = clamp(CAMERA_POSITION_WORLD.y + 120.0 - i_melt.y, 0.0, 190.0);
	float drift = textureLod(g_noise, vec2(v_pos.x + v_pos.z, v_pos.y * 2.0) / 1900.0 + TIME * vec2(0.004, 0.001), 0.0).r - 0.5;
	float seen = smoothstep(i_melt.x + low, i_melt.y + low, v_pos.y + drift * (i_melt.y - i_melt.x) * 0.9) * smoothstep(i_melt.w, i_melt.z, v_pos.y);
	// they are lost grain by grain: behind them stands the house of the clock, and no sky that one could paint over them
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy + 5.588238 * float(int(TIME * 60.0) & 63), vec2(0.06711056, 0.00583715))));
	if (smoothstep(i_lost.y, i_lost.x, length(v)) <= grain) discard;
	ALBEDO = mix(behind(d), lit, seen);
	FOG = vec4(0.0);
}
