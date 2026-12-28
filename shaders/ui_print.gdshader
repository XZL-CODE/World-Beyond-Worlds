// Whatever is drawn with this looks printed from a wood block: grain in the washes, small gaps in the lines.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D u_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 u_paper : source_color = vec3(0.914, 0.894, 0.847);
uniform float u_tall = 900.0;
varying vec2 p;

void vertex() { p = VERTEX; }

void fragment() {
	vec3 c = COLOR.rgb;
	float grain = texture(u_noise, p / 95.0).g;
	float wood = texture(u_noise, vec2(p.x / 1300.0, p.y / 34.0) + 0.3).r;
	float cloud = texture(u_noise, p / 520.0).r - 0.5;
	float dark = 1.0 - smoothstep(0.02, 0.2, dot(c, vec3(0.33)));
	c *= 1.0 + cloud * 0.16 * (1.0 - dark);
	// the printer wipes the block darker towards the top
	c *= mix(vec3(1.0), vec3(0.86, 0.89, 0.93), smoothstep(0.45, 0.0, p.y / u_tall) * (1.0 - dark));
	c = mix(c, u_paper, 0.16 * smoothstep(0.45, 0.75, wood) + 0.26 * smoothstep(0.55, 0.8, grain));
	COLOR = vec4(c, COLOR.a);
}
