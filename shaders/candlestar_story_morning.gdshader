// what stands beyond the open mouth of the lantern: a bowl of early sky over the hoop, seen from below
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
uniform float u_show = 0.0;
varying float v_up;

void vertex() {
	v_up = max(normalize(VERTEX).y, 0.0);
}

void fragment() {
	vec3 low = mix(vec3(0.98, 0.72, 0.48), vec3(0.72, 0.78, 0.76), smoothstep(0.0, 0.42, v_up));
	ALBEDO = mix(low, vec3(0.34, 0.52, 0.68), smoothstep(0.35, 1.0, v_up));
	ALPHA = u_show;
}
