// leaf for crowds drawn as MultiMeshes: the shared material without its per-instance tint, of which there is only room for a few thousand.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#define LEAF
#define instance
#include "lib/solid.gdshaderinc"
