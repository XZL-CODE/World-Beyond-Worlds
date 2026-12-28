// A sheet of handmade paper: fibres, a torn lip where it was pulled apart, a soft shadow under it.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D u_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 u_colour : source_color = vec4(0.914, 0.894, 0.847, 1.0);
uniform vec2 u_size = vec2(400.0, 100.0);
uniform vec4 u_torn = vec4(1.0);      // left, top, right, bottom: 1 torn, 0 a clean cut
uniform float u_margin = 26.0;        // room around the sheet for its shadow
uniform float u_rough = 1.0;
uniform float u_shadow = 0.34;
uniform vec3 u_window = vec3(0.0);     // a round hole: middle and radius
varying vec2 p;

void vertex() { p = UV * u_size; }

float tear(vec2 q, float amount, float seed) {
	float a = texture(u_noise, vec2(q.x / 1100.0, seed)).r - 0.5;
	float b = texture(u_noise, q / 260.0 + seed).g - 0.5;
	float c = texture(u_noise, q / 60.0 + seed * 1.7).r - 0.5;
	return (a * 15.0 + b * 7.0 + c * 1.8) * amount * u_rough;
}

float inside(vec2 q, float lip) {
	vec4 d = vec4(q.x, q.y, u_size.x - q.x, u_size.y - q.y) - u_margin;
	d.x += tear(q.yx, u_torn.x, 0.13) - lip * u_torn.x;
	d.y += tear(q, u_torn.y, 0.37) - lip * u_torn.y;
	d.z += tear(q.yx, u_torn.z, 0.61) - lip * u_torn.z;
	d.w += tear(q, u_torn.w, 0.83) - lip * u_torn.w;
	return min(min(d.x, d.y), min(d.z, d.w));
}

void fragment() {
	float d = inside(p, 0.0);
	float px = fwidth(p.x);
	float body = smoothstep(-px, px, d);
	float fuzz = texture(u_noise, p / 30.0).g;
	float face = smoothstep(-1.0, 2.0, inside(p, 2.0 + fuzz * 5.0));
	float cloud = texture(u_noise, p / 900.0).g - 0.5;
	vec2 f = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	float fibre = texture(u_noise, f * vec2(0.004, 0.024)).r - 0.5 + (texture(u_noise, p / 170.0).r - 0.5) * 0.6;
	vec3 c = u_colour.rgb * (1.0 + cloud * 0.055 + fibre * 0.022);
	c = mix(c * vec3(1.07, 1.075, 1.09), c, face);
	float under = smoothstep(-u_margin * 0.95, 4.0, inside(p - vec2(0.0, 5.0), 0.0));
	float shade = under * under * u_shadow;
	float a = body * u_colour.a;
	float all = a + shade * (1.0 - a);
	if (u_window.z > 0.0) {
		float rim = length(p - u_window.xy) - u_window.z;
		float line = (1.0 - smoothstep(0.8, 1.9, abs(rim))) * 0.9 + (1.0 - smoothstep(0.2, 1.0, abs(rim - 7.0))) * 0.55;
		c = mix(c, vec3(0.017, 0.019, 0.024), min(line, 1.0));
		all *= smoothstep(-1.6, -0.4, rim);
	}
	COLOR = vec4(mix(vec3(0.016, 0.019, 0.024), c, a / max(all, 0.001)), all * COLOR.a);
}
