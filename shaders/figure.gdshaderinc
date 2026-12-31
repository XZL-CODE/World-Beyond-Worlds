// People and what they wear. Fill c, n, ao, rough, trans, glow in fragment(), then call seen(); lit like solid.gdshaderinc.
#include "lib/air.gdshaderinc"
#include "lib/light.gdshaderinc"
#include "lib/rock.gdshaderinc"
#include "lib/wet.gdshaderinc"
global uniform float g_lamps;
global uniform float g_indoors;       // the traveller is in a room
global uniform vec4 g_feet;

// what a roof leaves of the sky's light, for the traveller and whoever is in the same room
float roofed(vec3 p) {
	return 1.0 - 0.6 * g_indoors * smoothstep(8.0, 5.0, distance(p, g_feet.xyz));
}

// felt and cotton catch the light at their edges: this lifts a small figure off the ground behind it
vec3 fuzz(vec3 c, vec3 n, vec3 rd) {
	return (c * 0.7 + 0.06) * sky_light(n) * PI * pow(1.0 - sat(abs(dot(n, rd))), 2.5) * 0.55;
}
