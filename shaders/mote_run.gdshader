// Light that runs once round the wall of the vessel when a mote world has been finished. UV: x round, y up, both 0..1.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, shadows_disabled, fog_disabled, depth_draw_never;
global uniform sampler2D g_noise : repeat_enable, filter_linear_mipmap;
uniform float u_at = 0.0;       // how far it has come, 0..1 and a little over
uniform float u_on = 0.0;
uniform vec3 u_color : source_color = vec3(1.0, 0.76, 0.42);

void fragment() {
	float behind = fract(u_at - UV.x);
	float done = step(1.0, u_at);
	float tail = exp(-behind * mix(7.0, 2.4, done)) * smoothstep(0.0, 0.006, behind);
	float a = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float y = 0.26 + 0.13 * k + 0.09 * sin(UV.x * 6.2832 * (2.0 + k) + k * 1.7) + 0.03 * sin(UV.x * 6.2832 * 9.0 + k * 4.0);
		float w = 0.004 + 0.016 * exp(-behind * 14.0);
		float off = UV.y - y;
		a += exp(-off * off / (w * w)) * (0.9 - 0.15 * k) + 0.18 * exp(-off * off / 0.0081);
	}
	float glint = smoothstep(0.62, 0.86, texture(g_noise, UV * vec2(38.0, 6.0) + TIME * 0.02).g);
	ALBEDO = u_color * a * (0.7 + 1.4 * glint) * tail * u_on;
}
