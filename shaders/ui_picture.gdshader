// A picture drawn in linear light, turned into the colours a file is kept in.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

void fragment() {
	vec3 c = clamp(textureLod(TEXTURE, UV, 0.0).rgb, 0.0, 1.0);
	COLOR = vec4(mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)), 1.0);
}
