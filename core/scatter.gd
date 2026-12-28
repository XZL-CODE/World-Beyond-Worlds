class_name Scatter
extends Node3D
## Draws thousands of trees and rocks: each a bare instance on the RenderingServer with its own levels of detail.

const SHADE := Vector2(200.0, 80.0)   ## metres after which trees and rocks throw no shadow, and low plants

var big: Array[Array] = []           ## rocks one has to walk round: [the room it takes up, hollow to the physics]

var _rids: Array[RID] = []
var _keep: Array[Resource] = []
var _bodies: Array[RID] = []


func _exit_tree() -> void:
	clear()


func clear() -> void:
	for r in _rids:
		RenderingServer.free_rid(r)
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	_rids.clear()
	_bodies.clear()
	big.clear()
	_keep.clear()


## props: names of the variants, picked by the eighth number of each row. reach: metres after which nothing is drawn.
## solid: a radius for trunks (cylinder), 0 for the prop's own shape, -1 for nothing to bump into.
func add(land: LandData, list: String, props: Array, reach := 1200.0, solid := -1.0, shadows := true, stretch := 1.0) -> void:
	var a: PackedFloat32Array = land.lists.get(list, PackedFloat32Array())
	var data: Array[PropData] = []
	for p: String in props:
		data.append(PropData.of(p))
		_keep.append(data[-1])
	for k in range(0, a.size(), 8):
		var t := LandData.row(a, k)
		if stretch != 1.0:
			t.basis = t.basis.scaled_local(Vector3(1, stretch, 1))
		put(data[int(a[k + 7]) % data.size()], t, reach, solid, shadows)


func _show(d: PropData, level: int, t: Transform3D, near: float, far: float, solid: float) -> RID:
	var r := RenderingServer.instance_create2(Mats.dress(d, level).get_rid(), get_world_3d().scenario)
	RenderingServer.instance_set_transform(r, t)
	RenderingServer.instance_geometry_set_visibility_range(r, near, far, 0.0 if near == 0.0 else 1.0, 1.0, RenderingServer.VISIBILITY_RANGE_FADE_DISABLED)
	if solid < 0.0:
		RenderingServer.instance_geometry_set_shader_parameter(r, "i_low", 1.0)
	_rids.append(r)
	return r


func put(d: PropData, t: Transform3D, reach := 1200.0, solid := -1.0, shadows := true) -> void:
	var size := t.basis.get_scale().x
	var last := d.levels.size() - 1
	var shade := (SHADE.y if solid < 0.0 else SHADE.x) if shadows else 0.0
	for i in d.levels.size():
		var far := d.from[i + 1] * size if i < last else reach
		var r := _show(d, i, t, d.from[i] * size, far, solid)
		RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	# up to four shadow maps draw it again, so each shadow is thrown by a mesh one step simpler than the one that is seen
	for i in range(mini(last, 1), last + 1):
		var near := d.from[maxi(i - 1, 0)] * size
		if near < shade:
			# a rock has one mesh, which the engine thins out: more so here, and a little smaller, so that it never darkens itself
			var r := _show(d, i, t if last else t.scaled_local(Vector3.ONE * 0.985), near, minf(d.from[i] * size, shade) if i < last else shade, solid)
			RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			if last == 0:
				RenderingServer.instance_geometry_set_lod_bias(r, 0.35)
	if solid < 0.0:
		return
	var b := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(b, get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(b, 2)
	PhysicsServer3D.body_set_collision_mask(b, 0)
	if solid > 0.0:
		var c := CylinderShape3D.new()
		c.radius = solid * size
		c.height = 6.0 * size
		_keep.append(c)
		PhysicsServer3D.body_add_shape(b, c.get_rid(), Transform3D(Basis(), Vector3(0, 2.6 * size, 0)))
		PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), t.origin))
	else:
		for i in d.shapes.size():
			PhysicsServer3D.body_add_shape(b, d.shapes[i].get_rid(), d.shape_at[i])
		PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, t)
		var room := t * d.bounds
		if maxf(room.size.x, room.size.z) > 2.8:
			big.append([room, not d.shapes[0] is ConvexPolygonShape3D])
	_bodies.append(b)
