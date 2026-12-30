shader_type spatial;
// laid over somebody who is only half here: lamplight in the edges, a breath of evening over their own colours
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z += 0.0004 * POSITION.w;      // a hair in front of what it lies on
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.4);
	ALBEDO = mix(vec3(0.115, 0.135, 0.185), vec3(0.42, 0.34, 0.26), rim) * (0.94 + 0.06 * sin(TIME * 0.9));
	ALPHA = 0.13 + 0.40 * rim;
}
