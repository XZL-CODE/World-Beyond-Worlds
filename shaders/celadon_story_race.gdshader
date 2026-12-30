// Water that hurries along a wooden channel. UV.y runs with it; i_run is how far its front has come, i_long the length in metres.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_never, blend_mix, ambient_light_disabled, specular_disabled;
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
instance uniform float i_run = 1.0;
instance uniform float i_long = 30.0;
varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	float along = (1.0 - UV.y) * i_long;
	float front = i_run * (i_long + 1.0);
	if (along > front) discard;
	vec2 q = vec2(UV.x * 0.5, along * 0.11 - TIME * 0.55);
	float a = texture(g_noise, q).r;
	float b = texture(g_noise, q * vec2(2.3, 2.1) + 0.37).g;
	float foam = smoothstep(0.55, 0.78, a * 0.6 + b * 0.5) + smoothstep(1.4, 0.0, front - along) * step(i_run, 0.999);
	vec3 n = normalize(vec3((a - 0.5) * 0.5, 1.0, (b - 0.5) * 0.5));
	vec3 light = g_sun_col * max(dot(n, g_sun_dir), 0.0) * 0.7 / PI + sky_light(n);
	vec3 col = mix(vec3(0.16, 0.30, 0.27), vec3(0.78, 0.82, 0.78), clamp(foam, 0.0, 1.0)) * light;
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ALPHA = mix(0.62, 0.95, clamp(foam, 0.0, 1.0)) * smoothstep(0.5, 0.42, abs(UV.x - 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	v_irr = vec3(0.0);
	v_rad = vec3(0.0);
	FOG = haze_at(CAMERA_POSITION_WORLD, v_pos, 0.0);
}
