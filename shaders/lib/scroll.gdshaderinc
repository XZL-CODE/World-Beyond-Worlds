// A painted world, small, on its own scroll in the last one: its paper is solid/inkscroll.gdshader, what rises out of it tiny_painted.gdshader.
// Both lay the same paper in the same light, so that nobody can tell where the hills begin. s: a place on the paper, seen from the middle
// of the little land and counted in its radii.
#include "air.gdshaderinc"
#include "light.gdshaderinc"
#include "rock.gdshaderinc"
#include "inkcloud_brush.gdshaderinc"
uniform float u_day = 0.4;        // how much of its own day comes through the paper

const vec3 OCHRE = vec3(0.560, 0.450, 0.300);
const vec3 MALACHITE = vec3(0.250, 0.480, 0.360);
const vec3 AZURITE = vec3(0.085, 0.260, 0.450);

vec3 sheet(vec2 s) {
	float fibre = texture(g_noise, s * vec2(0.7, 2.6)).r;
	float tea = smoothstep(0.35, 0.65, texture(g_noise, s * 0.31 + 0.2).g);
	return vec3(0.80, 0.770, 0.700) * (0.93 + 0.14 * fibre) * mix(vec3(1.0), vec3(0.965, 0.925, 0.850), tea);
}
// strongest where the land is
float day(vec2 s) { return u_day * mix(1.0, 0.5, smoothstep(0.8, 1.9, length(s))); }
