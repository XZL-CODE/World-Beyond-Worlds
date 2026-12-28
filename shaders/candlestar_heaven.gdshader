// The sky of the Candlestar Sea on a dome that goes with the eye.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;
#include "lib/air.gdshaderinc"
#include "candlestar_heaven.gdshaderinc"
varying vec3 v_dir;

void vertex() {
	v_dir = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
	vec3 d = normalize(v_dir);
	d.y = abs(d.y);
	ALBEDO = heaven(CAMERA_POSITION_WORLD, d);
}
