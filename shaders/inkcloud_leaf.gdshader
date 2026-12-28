// Gold leaf laid square by square over the sky, creased, with a dark seam where two leaves meet.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
#include "lib/air.gdshaderinc"
uniform float u_gold = 0.0;
varying vec3 v_dir;

void vertex() { v_dir = VERTEX; }

void fragment() {
	vec3 d = normalize(v_dir);
	vec2 p = vec2(atan(d.x, d.z) * 5.0, d.y * 6.2);
	p += (textureLod(g_noise, p * 0.11, 0.0).rg - 0.5) * 0.10;
	vec2 id = floor(p), f = abs(fract(p) - 0.5);
	float crease = texture(g_noise, p * 0.23 + id * 0.37).r * 0.6 + texture(g_noise, p * vec2(0.9, 0.5) + id * 0.11).b * 0.4;
	float seam = smoothstep(0.478, 0.497, max(f.x, f.y) + (crease - 0.5) * 0.02);
	float torn = smoothstep(0.60, 0.72, texture(g_noise, p * 0.071 + 0.2).g + crease * 0.12);
	vec3 gold = mix(vec3(0.50, 0.30, 0.085), vec3(1.05, 0.72, 0.27), crease * 0.8 + 0.3 * hash12(id));
	gold += g_sun_col * 0.10 * pow(sat(dot(d, g_sun_dir)), 6.0);
	ALBEDO = mix(gold, vec3(0.30, 0.17, 0.06), seam * 0.55);
	ALPHA = u_gold * smoothstep(0.03, 0.34, d.y) * (1.0 - 0.8 * torn);
}
