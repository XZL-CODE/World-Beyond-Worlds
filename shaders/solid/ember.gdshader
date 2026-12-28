// Live coals and the inside of a furnace: hot by day as by night, brighter and darker as the air moves over it.
// Vertex colour: what colour it burns. CUSTOM0: wear (how much of it is ash), glow (how hot), sway unused, phase.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, world_vertex_coords;
#include "../lib/air.gdshaderinc"
instance uniform vec4 i_tint : source_color = vec4(1.0);
instance uniform float i_lit = 1.0;  // for coals that must first be kindled
varying vec3 v_pos;
varying vec4 v_aux;

void vertex() {
	v_pos = VERTEX;
	v_aux = CUSTOM0;
}

void fragment() {
	vec3 p = v_pos;
	float breath = 0.80 + 0.20 * sin(TIME * 1.7 + v_aux.w * 20.0) * sin(TIME * 0.63 + v_aux.w * 7.0);
	float vein = texture(g_noise, p.xz * 1.9 + p.y * vec2(1.3, 0.7) + vec2(0.0, TIME * 0.015)).r;
	float ash = smoothstep(0.35, 0.65, vein + v_aux.x - 0.5) * v_aux.x;
	vec3 c = COLOR.rgb * COLOR.rgb * i_tint.rgb;
	float hot = v_aux.y * i_lit * breath * (1.0 - hush_at(p.xz));
	vec3 out_ = c * (0.55 + 0.9 * vein) * hot * 5.0 * (1.0 - 0.85 * ash);
	vec3 cold = vec3(0.05, 0.045, 0.042) * (0.5 + ash) * (g_amb_up + g_sun_col * 0.12);
	ALBEDO = out_ + cold * (1.0 - 0.7 * hot);
	FOG = haze_at(CAMERA_POSITION_WORLD, p, 0.0);
}
