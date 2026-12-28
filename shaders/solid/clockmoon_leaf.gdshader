// Needles, leaves and petals of this world. There are thousands, so they do without values of their own per copy.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#define LEAF
#define instance
#include "../lib/solid.gdshaderinc"
