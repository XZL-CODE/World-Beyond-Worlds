class_name Tiny
extends Node3D
## A whole world made small enough to hold: its real land, its landmarks at their places, and a spark for every light lit there.
##   var t := Tiny.new("isles", 0.68, 0.75);  add_child(t);  await t.make()
## radius: of the land, in metres. ball: of the round glass it lies in, to fill the water under it; 0 where there is none.
## Goes into the float, the tray, the hourglass, the globe, the scroll and the lantern.

const REACH := 600.0                  ## metres of the real world that are shown
const FOOT := -24.0                   ## and how far down the slice goes that is cut out of it

var id := ""
var radius := 1.0
var ball := 0.0
var made := false                     ## it can be seen
var tall := 1.5                       ## heights are drawn a little taller, or it would look flat
var sparks: Array[MeshInstance3D] = []

var _skin: MeshInstance3D
var _looks := {}                      ## see World.small()
var _arrays := []
var _marks := {}                      ## prop -> [transform, ...]
var _lights: Array[Vector3] = []
var _burns := []                       ## what burns there: a copy, for the thread may not read what the game writes
var _job := -1                        ## the thread that reads the land


func _init(world_id := "isles", metres := 1.0, ball_metres := 0.0) -> void:
	id = world_id
	radius = metres
	ball = ball_metres
	name = "Tiny_" + world_id


## Reads the land on a thread, then shows it. Await it, or let it come when it comes.
func make() -> void:
	_burns = (Game.lights.get(id, []) as Array).duplicate()
	_job = WorkerThreadPool.add_task(_read)
	while _job >= 0 and not WorkerThreadPool.is_task_completed(_job):
		await get_tree().process_frame
	_wait_for_job()
	await _build()
	made = true


## One thing in a frame: all of them together would stop the picture for a tenth of a second. The thread must not load them: meshes
## wait for the main thread, and that waits for the thread when the little land is taken away.
func _build() -> void:
	if _arrays.is_empty() or not is_inside_tree():
		return
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % _looks.skin)
	m.surface_set_material(0, mat)
	_skin = MeshInstance3D.new()
	_skin.mesh = m
	if _looks.skin != "tiny":          # a painting throws no shadow
		mat.set_shader_parameter("u_radius", radius)
		mat.set_shader_parameter("u_real", Vector2(REACH / radius, REACH / radius / tall))
		_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for what: String in _looks.needs:
		mat.set_shader_parameter(what, load(_looks.needs[what]))
	add_child(_skin)
	_skin.set_instance_shader_parameter("i_glow", 0.35)
	_arrays.clear()
	for prop: String in _marks:
		if PropData.exists(prop):
			await get_tree().process_frame
			if not is_inside_tree():
				return
			var d := PropData.of(prop)
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = Mats.dress(d, d.levels.size() - 1)
			many.instance_count = _marks[prop].size()
			for n in many.instance_count:
				many.set_instance_transform(n, _marks[prop][n])
			var i := MultiMeshInstance3D.new()
			i.multimesh = many
			i.visibility_range_end = radius * 60.0
			i.set_instance_shader_parameter("i_still", 1.0)
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(i)
	for p in _lights:
		var s := Fx.gleam(Color(1.0, 0.74, 0.40), radius * 0.05)
		s.position = p + Vector3.UP * radius * 0.012
		add_child(s)
		sparks.append(s)


## Nobody may take it away while the thread still writes into it.
func _exit_tree() -> void:
	_wait_for_job()


func _wait_for_job() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


## Tells its skin something.
func tell(what: String, value: Variant) -> void:
	if _skin:
		(_skin.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(what, value)


## How much of its own daylight it has, 0..1.
func glow(k: float) -> void:
	if _skin:
		_skin.set_instance_shader_parameter("i_glow", k)


## A place of the real world, in here.
func spot(p: Vector3) -> Vector3:
	var k := radius / REACH
	return Vector3(p.x * k, p.y * k * tall, p.z * k)


func _read() -> void:
	var file := "res://worlds/%s/land.res" % id
	if not ResourceLoader.exists(file):
		return
	var land: LandData = load(file)
	var w := World.of(id)
	w.land = land
	_looks = w.small()
	tall = _looks.tall
	var grid := mini(_looks.grid, 60 + int(radius * 700.0))      # nobody sees more in what is no larger than a hand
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
	# what lies beyond the rim is drawn in to it, so that it is round
	var h := PackedFloat32Array()
	var at_rim := PackedVector2Array()
	h.resize((grid + 1) * (grid + 1))
	at_rim.resize(h.size())
	var step := REACH * 2.0 / grid
	for j in grid + 1:
		for i in grid + 1:
			var p := Vector2(-REACH + i * step, -REACH + j * step).limit_length(REACH)
			at_rim[j * (grid + 1) + i] = p
			h[j * (grid + 1) + i] = y_at.call(p.x, p.y)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	pos.resize(h.size())
	nrm.resize(h.size())
	col.resize(h.size())
	for j in grid + 1:
		for i in grid + 1:
			var q := j * (grid + 1) + i
			var x := at_rim[q].x
			var z := at_rim[q].y
			var y := h[q]
			var a := h[j * (grid + 1) + maxi(i - 1, 0)]
			var b := h[j * (grid + 1) + mini(i + 1, grid)]
			var c := h[maxi(j - 1, 0) * (grid + 1) + i]
			var d := h[mini(j + 1, grid) * (grid + 1) + i]
			var up := Vector3((a - b) * tall, 2.0 * step, (c - d) * tall).normalized()
			var wet := sea and y < 0.0
			var m := land.mask.get_pixel(clampi(int((x / land.span + 0.5) * mn), 0, mn - 1), clampi(int((z / land.span + 0.5) * mn), 0, mn - 1))
			var tint := w.seen_from_above(Vector3(x, y, z), up, m)
			pos[q] = Vector3(x, 0.0 if wet else y * tall, z) * k
			nrm[q] = Vector3.UP if wet else up
			col[q] = Color(sqrt(tint.r), sqrt(tint.g), sqrt(tint.b), clampf(0.5 - y / 16.0, 0.0, 1.0) if sea else 0.0)
	var idx := PackedInt32Array()
	var inside := PackedByteArray()
	inside.resize(grid * grid)
	for j in grid:
		for i in grid:
			var near := Vector2(absf(-REACH + (i + 0.5) * step), absf(-REACH + (j + 0.5) * step)) - Vector2.ONE * step * 0.5
			if near.length() >= REACH:
				continue
			inside[j * grid + i] = 1
			var q := j * (grid + 1) + i
			idx.append_array(PackedInt32Array([q, q + 1, q + grid + 1, q + 1, q + grid + 2, q + grid + 1]))
	if ball > radius:
		_deep(pos, nrm, col, idx)
	elif _looks.skin == "tiny":
		for j in grid:
			for i in grid:
				if inside[j * grid + i] == 0:
					continue
				var q := j * (grid + 1) + i
				if i == 0 or inside[j * grid + i - 1] == 0:
					_cut(q + grid + 1, q, pos, nrm, col, idx, FOOT * k * tall)
				if i == grid - 1 or inside[j * grid + i + 1] == 0:
					_cut(q + 1, q + grid + 2, pos, nrm, col, idx, FOOT * k * tall)
				if j == 0 or inside[(j - 1) * grid + i] == 0:
					_cut(q, q + 1, pos, nrm, col, idx, FOOT * k * tall)
				if j == grid - 1 or inside[(j + 1) * grid + i] == 0:
					_cut(q + grid + 2, q + grid + 1, pos, nrm, col, idx, FOOT * k * tall)
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = pos
	_arrays[Mesh.ARRAY_NORMAL] = nrm
	_arrays[Mesh.ARRAY_COLOR] = col
	_arrays[Mesh.ARRAY_INDEX] = idx
	for l: Array in w.landmarks():
		var at: Vector3 = l[1]
		if not is_finite(at.y):          # on the ground as it is drawn here
			at.y = h[clampi(roundi((at.z + REACH) / step), 0, grid) * (grid + 1) + clampi(roundi((at.x + REACH) / step), 0, grid)]
			at.y = maxf(at.y, 0.0) if sea else at.y
		(_marks.get_or_add(l[0], []) as Array).append(Transform3D(Basis(Vector3.UP, l[2] if l.size() > 2 else 0.0).scaled(Vector3.ONE * k * (l[3] if l.size() > 3 else 1.6)), Vector3(at.x * k, at.y * k * tall, at.z * k)))
	for p: Array in _burns:
		_lights.append(Vector3(p[0] * k, p[1] * k * tall, p[2] * k))
	w.free()


## Where the slice has been cut out of its world one sees the earth it is made of. From corner a to corner b along the rim, down to y.
func _cut(a: int, b: int, pos: PackedVector3Array, nrm: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array, y: float) -> void:
	var first := pos.size()
	for q: int in [a, b]:
		var p := pos[q]
		var c := col[q]
		var out := Vector3(p.x, 0.0, p.z).normalized()
		pos.append(p)
		pos.append(Vector3(p.x, minf(y, p.y), p.z))
		nrm.append(out)
		nrm.append(out)
		col.append(Color(c.r * 0.86, c.g * 0.84, c.b * 0.83, 0.0))
		col.append(Color(c.r * 0.62, c.g * 0.60, c.b * 0.60, 0.0))
	idx.append_array(PackedInt32Array([first, first + 1, first + 2, first + 2, first + 1, first + 3]))


## The water under the little land down to the round wall.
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
