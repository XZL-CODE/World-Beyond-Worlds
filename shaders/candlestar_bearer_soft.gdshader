// Makes a shadow on paper of an outline: soft at the edge, softer the farther up, and paler where their own lantern shines through.
// r: how dark, g: the light of that lantern
shader_type canvas_item;
uniform vec2 u_soft = vec2(0.0035, 0.0110);      // how far the edge is washed out below and above, in parts of the picture
uniform vec4 u_lamp = vec4(0.5, 0.5, 0.03, 0.0); // where the lantern is, how far its light goes, how bright

void fragment() {
	float wide = mix(u_soft.x, u_soft.y, smoothstep(0.85, 0.25, UV.y));
	float dark = 0.0;
	for (int i = 0; i < 24; i++) {
		float a = float(i) * 2.39996;
		dark += textureLod(TEXTURE, UV + vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 24.0) * wide, 0.0).a;
	}
	vec2 to = (UV - u_lamp.xy) / u_lamp.z;
	float shine = exp(-dot(to, to)) * u_lamp.w;
	COLOR = vec4(dark / 24.0 * (1.0 - 0.75 * shine), shine, 0.0, 1.0);
}
