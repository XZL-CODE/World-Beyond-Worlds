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
	vec3 eye = CAMERA_POSITION_WORLD;
	float tall = eye.y - g_sky.w;
	float to = tall / max(-d.y, 1e-4);
	vec3 p = eye + d * to;
	// between the sheet of core/sea.gd and the paper the mirror goes on, as clear as that sheet is at its rim
	bool wet = tall > 0.0 && d.y < 0.0 && dot(p.xz, p.xz) < LANTERN.x * LANTERN.x;
	vec3 r = vec3(d.x, tall > 0.0 && !wet ? d.y : abs(d.y), d.z);
	vec3 c = heaven_seen(wet ? p : eye, r, tall <= 0.0 ? 0.0 : (wet ? -tall : tall), wet ? to : 0.0);
	vec4 air = haze_at(eye, p, 0.0);
	ALBEDO = wet ? mix(c * vec3(0.93, 0.95, 0.98), air.rgb, air.a) : c;
}
