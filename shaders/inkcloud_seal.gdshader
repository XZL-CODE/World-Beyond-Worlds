// The sun of a painted world: a square seal of vermilion.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "lib/air.gdshaderinc"
#include "lib/seal.gdshaderinc"
uniform float u_show = 1.0;
uniform vec3 u_red = vec3(0.60, 0.036, 0.016);
uniform vec3 u_paper = vec3(0.84, 0.79, 0.70);

void fragment() {
	vec2 p = vec2(1.0 - UV.x, 1.0 - UV.y) * 2.2 - 1.1;
	float grit = texture(g_noise, p * 0.31).r * 0.6 + texture(g_noise, p * 1.1).g * 0.4;
	vec2 cut = seal_at(p, grit, max(fwidth(p.x) * 1.2, 0.012));
	vec3 red = u_red * (0.82 + 0.36 * grit) * 1.6;
	ALBEDO = mix(red, u_paper * 0.95, cut.y);
	ALPHA = u_show * cut.x;
}
