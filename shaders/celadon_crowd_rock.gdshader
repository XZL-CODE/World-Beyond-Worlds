// rock for crowds drawn as MultiMeshes: the shared material without its per-instance tint, of which there is only room for a few thousand.
shader_type spatial;
render_mode world_vertex_coords;
#define ROCK
#define instance
#define GROUNDED
#include "lib/solid.gdshaderinc"
