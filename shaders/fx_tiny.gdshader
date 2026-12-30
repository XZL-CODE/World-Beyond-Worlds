// The small world inside a keepsake, lit from within. Vertex colour is its albedo; UV2.x is 1 on its water.
shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled, fog_disabled;
#include "lib/air.gdshaderinc"
global uniform float g_lamps;
varying vec3 v_n;
varying vec3 v_pos;
varying float v_water;

void vertex() {
	v_n = NORMAL;
	v_pos = VERTEX;
	v_water = UV2.x;
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 sun = normalize(vec3(0.5, 0.55, -0.35));
	float day = max(dot(n, sun), 0.0);
	vec3 c = COLOR.rgb * (vec3(0.20, 0.27, 0.38) + vec3(1.05, 0.74, 0.44) * day);
	vec3 rd = normalize(v_pos - CAMERA_POSITION_WORLD);
	float glitter = texture(g_noise, v_pos.xz * 5.0 + TIME * 0.03).b;
	c += v_water * vec3(1.0, 0.72, 0.42) * pow(max(dot(reflect(rd, vec3(0.0, 1.0, 0.0)), sun), 0.0), 6.0) * (0.3 + glitter);
	float rim = max(1.0 - abs(dot(rd, n)), 0.0);
	rim *= rim;
	c += vec3(1.0, 0.70, 0.40) * rim * 0.16;
	ALBEDO = c * mix(1.0, 0.5, g_lamps);
}
