// Whoever carries the lantern, as they are drawn for their own shadow: nothing but an outline (worlds/candlestar/bearer.gd).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, ambient_light_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
}
