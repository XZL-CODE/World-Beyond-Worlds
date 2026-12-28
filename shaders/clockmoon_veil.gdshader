// A patch of plain sky over the place the light comes from, so that the clock is the only moon.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, ambient_light_disabled, depth_draw_never;
#include "lib/air.gdshaderinc"
varying vec3 v_dir;

void vertex() {
	v_dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 d = normalize(v_dir);
	vec4 cl = clouds(d);
	ALBEDO = cl.rgb + cl.a * sky_base(d, 1.0);
	ALPHA = smoothstep(0.5, 0.42, length(UV - 0.5)) * (1.0 - smoothstep(0.5, 1.0, luma(g_sun_col)));
}
