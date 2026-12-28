// Crags and boulders of this world. There are thousands, so they do without values of their own per copy.
shader_type spatial;
render_mode cull_back, world_vertex_coords;
#define ROCK
#define instance
#include "../lib/solid.gdshaderinc"
