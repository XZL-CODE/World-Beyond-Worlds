// Close by: the lens looks through, see lib/open.gdshaderinc.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#define LEAF
#define instance
#define OPEN
#include "../lib/solid.gdshaderinc"
