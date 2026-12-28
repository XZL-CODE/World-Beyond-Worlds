extends Warden
## A paper bird that stands in for a great creature until that one is finished: it comes, waits for a rider, carries and goes.

const WIDE := 12.0

var lying := false
var _t := 0.0
var _wings: Array[MeshInstance3D] = []


func _init() -> void:
	super()
	seat.position = Vector3(0, 0.6, 0)
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_color(Color(0.9, 0.88, 0.82))
		for v: Vector3 in [Vector3(0, 0, -5), Vector3(side * WIDE, 0, 2), Vector3(0, 0, 4)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.86, 0.84, 0.78)
		m.material_override = mat
		add_child(m)
		_wings.append(m)


func come(at: Vector3, yaw := 0.0) -> void:
	rotation = Vector3(0, yaw, 0)
	var from := at + Vector3(0, 60, 80)
	var t := 0.0
	while t < 1.0:
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / 4.0)
		global_position = from.lerp(at + Vector3.UP * 0.8, smoothstep(0.0, 1.0, t))
	lying = true


func wait_for_rider() -> void:
	var p := world.player
	var spot := Spot.new("ui.use.ride", 4.0)
	spot.rank = 2
	seat.add_child(spot)
	spot.on_use = func() -> void: p.ride(seat)
	while p.mode != Player.Mode.RIDE and is_inside_tree():
		await get_tree().process_frame
	spot.queue_free()
	mounted.emit()


func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	lying = false
	await follow(curve, seconds, ease_in, ease_out)


func go() -> void:
	queue_free()


## The dragon's: flat on the cliff, then its eyes.
func lie_on(where: Transform3D) -> void:
	global_transform = where


func dot(_which: int) -> void:
	await get_tree().create_timer(0.6).timeout


func _process(delta: float) -> void:
	_t += delta
	for i in 2:
		_wings[i].rotation.z = sin(_t * 3.0) * 0.3 * (1.0 if i == 0 else -1.0) * (0.2 if lying else 1.0)
