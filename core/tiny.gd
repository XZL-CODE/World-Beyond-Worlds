class_name Tiny
extends Node3D
## A whole world made small enough to hold: its real land, its landmarks at their places, and a spark for every light lit there.
##   var t := Tiny.new("isles", 0.68, 0.75);  add_child(t);  await t.make()
## radius: of the land, in metres. ball: of the round glass it lies in, to fill the water under it; 0 where there is none.
## Goes into the float, the tray, the hourglass, the globe, the scroll and the lantern.

const GRID := 150
const REACH := 600.0                  ## metres of the real world that are shown
const TALL := 1.5                     ## heights are drawn a little taller, or it would look flat

var id := ""
var radius := 1.0
var ball := 0.0
var sparks: Array[MeshInstance3D] = []

var _skin: MeshInstance3D
var _arrays := []
var _marks: Array = []                ## [prop, transform]
var _lights: Array[Vector3] = []
var _job := -1                        ## the thread that reads the land


func _init(world_id := "isles", metres := 1.0, ball_metres := 0.0) -> void:
	id = world_id
	radius = metres
	ball = ball_metres
	name = "Tiny_" + world_id


## Reads the land on a thread, then shows it. Await it, or let it come when it comes.
func make() -> void:
	_job = WorkerThreadPool.add_task(_read)
	while _job >= 0 and not WorkerThreadPool.is_task_completed(_job):
		await get_tree().process_frame
	_wait_for_job()
	if _arrays.is_empty() or not is_inside_tree():
		return
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tiny.gdshader")
	m.surface_set_material(0, mat)
	_skin = MeshInstance3D.new()
	_skin.mesh = m
	add_child(_skin)
	_skin.set_instance_shader_parameter("i_glow", 0.35)
	for l: Array in _marks:
		if PropData.exists(l[0]):
			var d := PropData.of(l[0])
			var i := MeshInstance3D.new()
			i.mesh = Mats.dress(d, d.levels.size() - 1)
			i.transform = l[1]
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(i)
	for p in _lights:
		var s := Fx.gleam(Color(1.0, 0.74, 0.40), radius * 0.05)
		s.position = p + Vector3.UP * radius * 0.012
		add_child(s)
		sparks.append(s)
	_arrays.clear()


## Nobody may take it away while the thread still writes into it.
func _exit_tree() -> void:
	_wait_for_job()


func _wait_for_job() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


## How much of its own daylight it has, 0..1.
func glow(k: float) -> void:
	if _skin:
		_skin.set_instance_shader_parameter("i_glow", k)


## A place of the real world, in here.
func spot(p: Vector3) -> Vector3:
	var k := radius / REACH
	return Vector3(p.x * k, p.y * k * TALL, p.z * k)


func _read() -> void:
	var file := "res://worlds/%s/land.res" % id
	if not ResourceLoader.exists(file):
		return
	var land: LandData = load(file)
	var w := World.of(id)
	w.land = land
	var sea := w.has_sea()
	var k := radius / REACH
	var n := land.height.get_width()
	var mn := land.mask.get_width()
	var img: Image = land.height.duplicate()
	img.convert(Image.FORMAT_RF)
	var high := img.get_data().to_float32_array()
	img = null
	var y_at := func(x: float, z: float) -> float:
		var i := clampi(int((x / land.span + 0.5) * (n - 1)), 0, n - 1)
		var j := clampi(int((z / land.span + 0.5) * (n - 1)), 0, n - 1)
		return land.low + high[j * n + i] * (land.high - land.low)
	var h := PackedFloat32Array()
	h.resize((GRID + 1) * (GRID + 1))
	var step := REACH * 2.0 / GRID
	for j in GRID + 1:
		for i in GRID + 1:
			var x := -REACH + i * step
			var z := -REACH + j * step
			h[j * (GRID + 1) + i] = y_at.call(x, z)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	pos.resize(h.size())
	nrm.resize(h.size())
	col.resize(h.size())
	for j in GRID + 1:
		for i in GRID + 1:
			var q := j * (GRID + 1) + i
			var x := -REACH + i * step
			var z := -REACH + j * step
			var y := h[q]
			var a := h[j * (GRID + 1) + maxi(i - 1, 0)]
			var b := h[j * (GRID + 1) + mini(i + 1, GRID)]
			var c := h[maxi(j - 1, 0) * (GRID + 1) + i]
			var d := h[mini(j + 1, GRID) * (GRID + 1) + i]
			var up := Vector3((a - b) * TALL, 2.0 * step, (c - d) * TALL).normalized()
			var wet := sea and y < 0.0
			var m := land.mask.get_pixel(clampi(int((x / land.span + 0.5) * mn), 0, mn - 1), clampi(int((z / land.span + 0.5) * mn), 0, mn - 1))
			var tint := w.seen_from_above(Vector3(x, y, z), up, m)
			pos[q] = Vector3(x, 0.0 if wet else y * TALL, z) * k
			nrm[q] = Vector3.UP if wet else up
			col[q] = Color(sqrt(tint.r), sqrt(tint.g), sqrt(tint.b), 1.0 if wet else 0.0)
	var idx := PackedInt32Array()
	for j in GRID:
		for i in GRID:
			var x := -REACH + (i + 0.5) * step
			var z := -REACH + (j + 0.5) * step
			if x * x + z * z > REACH * REACH:
				continue
			var q := j * (GRID + 1) + i
			idx.append_array(PackedInt32Array([q, q + 1, q + GRID + 1, q + 1, q + GRID + 2, q + GRID + 1]))
	if ball > radius:
		_deep(pos, nrm, col, idx)
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = pos
	_arrays[Mesh.ARRAY_NORMAL] = nrm
	_arrays[Mesh.ARRAY_COLOR] = col
	_arrays[Mesh.ARRAY_INDEX] = idx
	for l: Array in w.landmarks():
		var at: Vector3 = l[1]
		var y: float = maxf(y_at.call(at.x, at.z), 0.0 if sea else -INF) if not is_finite(at.y) else at.y
		_marks.append([l[0], Transform3D(Basis(Vector3.UP, l[2] if l.size() > 2 else 0.0).scaled(Vector3.ONE * k * (l[3] if l.size() > 3 else 1.6)), Vector3(at.x * k, y * k * TALL, at.z * k))])
	for p: Array in Game.lights.get(id, []):
		_lights.append(Vector3(p[0] * k, p[1] * k * TALL, p[2] * k))
	w.free()


## The water, or the earth, under the little land down to the round wall.
func _deep(pos: PackedVector3Array, nrm: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array) -> void:
	const RINGS := 14
	const PARTS := 72
	var up := sqrt(ball * ball - radius * radius)      # the land lies this far under the middle of the ball
	var first := pos.size()
	for i in RINGS + 1:
		var a := lerpf(-asin(up / ball), -PI * 0.5, float(i) / RINGS)
		var tint := Color(0.13, 0.33, 0.34).lerp(Color(0.012, 0.045, 0.075), sqrt(float(i) / RINGS))
		for k in PARTS + 1:
			var t := TAU * k / PARTS
			var n := Vector3(cos(a) * cos(t), sin(a), cos(a) * sin(t))
			pos.append(n * ball * 0.995 + Vector3.UP * up)
			nrm.append(n)
			col.append(Color(sqrt(tint.r), sqrt(tint.g), sqrt(tint.b), 0.0))
	for i in RINGS:
		for k in PARTS:
			var p := first + i * (PARTS + 1) + k
			idx.append_array(PackedInt32Array([p, p + 1, p + PARTS + 1, p + 1, p + PARTS + 2, p + PARTS + 1]))
