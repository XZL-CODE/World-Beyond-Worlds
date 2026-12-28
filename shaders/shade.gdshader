// How high you must stand at each place to see the sun over the hills. Redrawn when the sun moves.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
global uniform vec4 g_land;
global uniform sampler2D g_height : repeat_disable, filter_linear_mipmap;
uniform vec3 u_dir = vec3(0.4, 0.5, 0.4);

void fragment() {
	vec2 p = (UV - 0.5) * g_land.x;
	float flat_len = max(length(u_dir.xz), 1e-3);
	vec2 s = u_dir.xz / flat_len;
	float rise = u_dir.y / flat_len;
	float top = g_land.z - 100.0;
	float t = 7.0;
	for (int i = 0; i < 72; i++) {
		vec2 q = p + s * t;
		if (max(abs(q.x), abs(q.y)) > g_land.x * 0.5) break;
		float y = textureLod(g_height, ((q / g_land.x + 0.5) * (g_land.y - 1.0) + 0.5) / g_land.y, 1.0).r * g_land.w + g_land.z;
		top = max(top, y - rise * t);
		t += max(2.0, t * 0.055);
	}
	COLOR = vec4((top - g_land.z) / g_land.w, 0.0, 0.0, 1.0);
}
