class_name Kiln
extends SubViewport
## Where the graphics chip's programs are made before anything is drawn with them.
##
## The engine asks for a program the moment a thing is first drawn, and stands still until it is there. A world needs more than a
## hundred; a Mac that had never run the game took three and a half minutes over them, and its window looked dead all the while. So a grain
## of everything a world is ever drawn with (see Needs) is put in here first, out of sight, under a tiny picture of its own. Other
## threads then make the programs, while the window lives on and says how far they are. Afterwards the machine remembers them.
##   kiln.fire("isles")          begins
##   await kiln.asked()          all has been asked for: from now on things of that world may come to be, ...
##   await kiln.burnt()          ... and may be drawn when all is made
##   kiln.share                  how far it is, 0..1
##   kiln.ahead(["celadon"])     the same without haste, while somebody plays: whenever nothing much moves (rest), a little of it

const SKIN := 1                         ## how a mesh is drawn: moved by bones,
const MANY := 2                         ## as one of many,
const COLOR := 4                        ## each with a colour of its own,
const CUSTOM := 8                       ## or with four numbers of its own

const SLICE := 5                        ## milliseconds of a picture that may be spent on asking
const FEW := 2                          ## grains at a time while their programs have to be made: so often it can be said how far it is,
const LOTS := 16                        ## and when the machine knows them already, as at every start but the first
const SEEN := 1                         ## the layer of what is drawn in here,
const HIDDEN := 2                       ## and of grains that are not drawn yet
const APART: Array[String] = ["label", "dust"]     ## stand in the list, too, but are no shaders of ours: letters, and how particles move
const FLAT: Array[String] = ["post", "clouds", "shade", "candlestar_bearer_soft", "ui_paper", "ui_print", "ui_map", "ui_picture"]    ## what pages and finished pictures are printed with

var share := 1.0
var doing := ""                         ## what it is at just now, for the diary
var rest := false                       ## nobody would notice now if a picture came late
var dropped := false                    ## nobody wants the world any more that was being got ready last

var _eye: Camera3D
var _busy := false                      ## a world is being got ready
var _asking := false                    ## and not everything has been asked for yet
var _next: Array[String] = []           ## the worlds that are being got ready ahead
var _turn := 0                          ## counts the times that began: a newer one ends the one before
var _shaders: Dictionary = {}           ## by name, and kept for good: their programs last only as long as they do,
var _airs: Dictionary = {}              ## and those of moving particles as long as one of their kind is there
var _made: Dictionary = {}              ## the pairs that have been drawn here
var _want: Array = []                   ## those that are in work

var _grains: Array[RID] = []
var _loads: Array[float] = []           ## how much work there is about each of them
var _clay: Array[RID] = []              ## they and what they are made of,
var _things: Array[Node] = []           ## the few apart that have to be nodes

var _marks: Array[Array] = []           ## [a job that is done once all before it are under way, how much work lay before it]
var _whole := 0.0
var _behind := 0.0                      ## how much of it is
var _slice := 0


func _init() -> void:
	name = "Kiln"
	process_mode = Node.PROCESS_MODE_ALWAYS
	# the size of a small window, so that whatever enlarges the picture is asked for nothing unusual; without a graphics chip as small as can be
	size = Vector2i(320, 200) if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU else Vector2i(1280, 800)
	own_world_3d = true
	use_hdr_2d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _exit_tree() -> void:
	_clear()
	for m in _marks:
		WorkerThreadPool.wait_for_task_completion(m[0])
	_marks.clear()


## Without a screen nothing is drawn, so nothing is needed. Tools and tests leave it out, too, unless they ask for it.
static func cold() -> bool:
	return DisplayServer.get_name() == "headless" or OS.has_environment("WBW_STAY") and not OS.has_environment("WBW_KILN")


## Has everything made that this world is drawn with.
func fire(id: String) -> void:
	if cold() or _busy:
		return
	_busy = true
	_asking = true
	doing = "translating"
	dropped = false
	_next = []
	_turn += 1
	_clear()
	_want = Needs.PAIRS.filter(func(p: Array) -> bool: return id in p[4].split(" ") and not _made.has(p))
	var letters := _want.filter(func(p: Array) -> bool: return p[0] == "label")
	_want = letters + _want.filter(func(p: Array) -> bool: return p[0] != "label")
	var names: Array[String] = []
	_whole = 1.0
	_behind = 0.0
	share = 0.0 if _want.size() else 1.0
	for m in _marks:
		m[1] = 0.0                        # what is left of a world that was given up is no work for this one
	for p: Array in _want:
		_whole += _heavy(p[0]) * 5.0
		if not _shaders.has(p[0]) and not names.has(p[0]):
			names.append(p[0])
			_whole += _heavy(p[0])
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _eye == null:
		await _light()
	# While programs are being made the engine can translate nothing, and stands still for whatever wants to be until all of them are done.
	# So one that was begun ahead is let be finished, and then all that this world needs is translated before the next one is asked for. How
	# particles move, and letters, one by one:
	var airs := _want.filter(func(p: Array) -> bool: return p[0] == "dust" and not _airs.has(p[1]))
	if airs.size() + letters.size() + names.size():
		await _through()
	for p: Array in airs:
		_air(p[1])
		await _picture()
	for p: Array in letters:
		_grain(p)
	if letters.size():
		await _picture()
		await _through()
	# the shaders by the engine's other threads:
	for n in names:
		if _over():
			break
		_fetch(n)
		mark(_heavy(n))
		if Time.get_ticks_msec() - _slice > SLICE:
			await get_tree().process_frame
			_slice = Time.get_ticks_msec()
	await _through()
	# Then a grain of every pair. The next picture asks for all the programs it needs.
	doing = "programs"
	var first := letters.size()
	await _in_batches(_want.size() - first, 3.0, func(i: int) -> float:
		_grain(_want[first + i])
		return _loads[first + i])
	_asking = false


## Until everything has been asked for.
func asked() -> void:
	while _asking:
		await get_tree().process_frame


## Until everything is made.
func burnt() -> void:
	if not _busy:
		return
	await asked()
	await _through()                      # also when nobody wants that world any more: it is taken away next, and must not be in use then
	if not dropped:
		# So far there are only programs that can do everything. Drawing brings out faster ones, made for just this light and these shadows.
		doing = "faster programs"
		await _in_batches(_grains.size(), 2.0, func(i: int) -> float:
			RenderingServer.instance_set_layer_mask(_grains[i], SEEN)
			return _loads[i])
		await _picture()
		await _through()
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not dropped:
		for p: Array in _want:
			_made[p] = true
	_clear()
	share = 1.0
	doing = ""
	_busy = false


## The world that is being got ready is not wanted any more. What the other threads have been given they will finish, but no more is asked for.
func drop() -> void:
	dropped = _busy


## Gets other worlds ready while somebody plays in this one, so that nobody has to wait at their borders.
func ahead(ids: Array[String]) -> void:
	if cold() or _busy or _next == ids:
		return
	_next = ids
	_turn += 1
	var mine := _turn
	_clear()
	for id in ids:
		for p in Needs.PAIRS:
			if not id in p[4].split(" ") or _made.has(p):
				continue
			for step in 3:                # its shader, a grain of it, and the drawing of that
				if step == 0 and _shaders.has(p[0]):
					continue
				while not _may():
					await get_tree().create_timer(0.4).timeout
				if step == 0:
					await _through()      # the engine may have asked for something itself meanwhile
				if mine != _turn or Main.going > 0:
					return
				match step:
					0: _fetch(p[0])
					1: _grain(p)
					2:
						RenderingServer.instance_set_layer_mask(_grains[-1], SEEN)
						render_target_update_mode = SubViewport.UPDATE_ONCE
				await _picture()
				await _through()
				if mine != _turn:
					return
			_made[p] = true
			_clear()


## Nobody would notice now if a picture came late: nothing much moves, or a page lies over everything. But while the picture is being timed,
## nothing else may be under way.
func _may() -> bool:
	return (rest or get_tree().paused) and not (Main.it._sheet.visible or Main.it._settling or Main.it.quality._fitting)


## Does something for so many grains, a few to a picture, and leaves a mark behind what each picture has asked for. While two marks still
## wait nothing more is asked for: should the engine wait for the others after all, for whatever reason, it is not for long.
func _in_batches(many: int, times: float, what: Callable) -> void:
	var some := FEW
	var i := 0
	while i < many and not _over():
		var heavy := 0.0
		for n in mini(some, many - i):
			heavy += what.call(i)
			i += 1
		await _picture()
		mark(heavy * times)
		await get_tree().process_frame
		some = maxi(some / 2, FEW) if marked() else mini(some * 2, LOTS)
		while _marks.size() > 1 and not _over():
			await get_tree().process_frame


## No more is to be asked for: nobody wants this world any more, or the game is being closed, and that waits until nothing is under way.
func _over() -> bool:
	return dropped or Main.going > 0


## Until the next picture is drawn. While another window lies over this one the engine draws none; then this has one drawn that nobody sees,
## so that whoever looks at something else meanwhile comes back to a world that is ready.
func _picture() -> void:
	var drawn := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() == drawn:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw():
			RenderingServer.force_draw(false)
			return


## A job that does nothing. Its turn comes when all that was asked for before it is under way: then marked() is false again.
func mark(heavy := 0.0) -> void:
	_marks.append([WorkerThreadPool.add_task(func() -> void: pass), heavy])


func marked() -> bool:
	return not _marks.is_empty()


func _process(_delta: float) -> void:
	while _marks.size() and WorkerThreadPool.is_task_completed(_marks[0][0]):
		WorkerThreadPool.wait_for_task_completion(_marks[0][0])
		_behind += _marks.pop_front()[1]
		if _busy:
			share = maxf(share, minf(_behind / _whole, 0.99))


## Until the other threads have done all they were given: as many jobs as there are threads for work in the background wait for each other,
## and they can only all be there when nothing else is under way. One large program may take longer than they wait: then they part, so that
## whatever else has come in gets its turn, and meet again. (Not for ever: it has to end on a machine that counts its threads otherwise, too.)
func _through() -> void:
	var threads := OS.get_processor_count()
	var many := clampi(int(threads * float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio"))), 1, threads - 1)
	var lock := Mutex.new()
	for meeting in 12:
		var here: Array[int] = [0]
		var jobs: Array[int] = []
		for i in many:
			jobs.append(WorkerThreadPool.add_task(_meet.bind(here, lock, many)))
		for j in jobs:
			while not WorkerThreadPool.is_task_completed(j):
				await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(j)
		if here[0] >= many or Main.going > 0:
			return


static func _meet(here: Array[int], lock: Mutex, many: int) -> void:
	lock.lock()
	here[0] += 1
	lock.unlock()
	var began := Time.get_ticks_msec()
	while true:
		lock.lock()
		if here[0] < many and (Time.get_ticks_msec() - began > 8000 or Main.going > 0):
			here[0] = -1000             # one is still missing: this meeting is over for all of them
		var over := here[0] < 0 or here[0] >= many
		lock.unlock()
		if over:
			return
		OS.delay_msec(2)


## The light of the worlds, the way this machine enlarges a picture, and what pages are printed with: the engine's own programs, too, are
## made when they are first needed, but those it stands still for. So one thing after the other, a picture in between. Nothing with a
## shape is among them: it would be waited for, and the programs that light a thing take the longest of all.
func _light() -> void:
	_eye = Camera3D.new()
	_eye.cull_mask = SEEN
	add_child(_eye)
	await _picture()
	scaling_3d_scale = 0.5
	# Warm both Metal paths, ending with the one the world will use for its materials.
	var metal := Quality.supports_metal_high()
	var high: bool = metal and Save.prefs.quality == "high"
	if metal:
		Quality.set_scaler(self, not high)
		await _picture()
	Quality.set_scaler(self, high)
	await _picture()
	var sun := Sky3D.lamp()
	sun.shadow_caster_mask = SEEN         # who is hidden throws no shadow either, or the window would wait for the programs of that
	add_child(sun)
	var lamp := OmniLight3D.new()         # from the first lamp on the engine wants one more program for whatever throws a shadow
	lamp.visible = false
	add_child(lamp)
	await _picture()
	var air := WorldEnvironment.new()
	air.environment = Sky3D.air()
	add_child(air)
	await _picture()
	for f in FLAT:
		var r := ColorRect.new()
		r.size = Vector2(8, 8)
		r.material = ShaderMaterial.new()
		(r.material as ShaderMaterial).shader = load("res://shaders/%s.gdshader" % f)
		add_child(r)
		await _picture()
		r.hide()


## About how long the programs of a shader take to make: those that are lit are many times as large.
func _heavy(n: String) -> float:
	return 6.0 if n in Needs.LIT else 1.0


## How particles move is worked out by the graphics chip, by a program for every kind: where they begin, whether they swell, whether they whirl.
static func stir(m: ParticleProcessMaterial) -> int:
	return m.emission_shape | (16 if m.scale_curve else 0) | (32 if m.turbulence_enabled else 0)


## Particles that move in just this way.
func _air(form: int) -> ParticleProcessMaterial:
	if not _airs.has(form):
		var m := ParticleProcessMaterial.new()
		m.emission_shape = (form & 15) as ParticleProcessMaterial.EmissionShape
		m.scale_curve = Fx._swell() if form & 16 else null
		m.turbulence_enabled = form & 32 != 0
		m.color_ramp = Fx._ramp(0)
		m.get_rid()
		_airs[form] = m
	return _airs[form]


## Has a shader translated.
func _fetch(n: String) -> void:
	_shaders[n] = load("res://shaders/%s.gdshader" % n) if not n in APART else null
	if _shaders[n]:
		_shaders[n].get_rid()


## Three corners in one point: a mesh of just this kind, of which nothing is ever seen.
func _grain(p: Array) -> void:
	var rs := RenderingServer
	var form: int = p[1]
	var how: int = p[3]
	_loads.append(_heavy(p[0]))
	if p[0] == "label":
		var l := Label3D.new()
		l.billboard = form as BaseMaterial3D.BillboardMode
		l.text = "·"
		l.shaded = false
		l.double_sided = false
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_put(l)
		return
	if p[0] == "dust":
		var q := Fx._emitter(Fx.KINDS.light)
		q.process_material = _air(form)
		q.amount = 1
		q.one_shot = false
		q.emitting = true
		_put(q)
		return
	var d := {primitive = p[2], format = form, vertex_count = 3, aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0), uv_scale = Vector4()}
	d.vertex_data = _blank(rs.mesh_surface_get_format_vertex_stride(form, 3) + rs.mesh_surface_get_format_normal_tangent_stride(form, 3))
	if rs.mesh_surface_get_format_attribute_stride(form, 3):
		d.attribute_data = _blank(rs.mesh_surface_get_format_attribute_stride(form, 3))
	if rs.mesh_surface_get_format_skin_stride(form, 3):
		d.skin_data = _blank(rs.mesh_surface_get_format_skin_stride(form, 3))
	if form & Mesh.ARRAY_FORMAT_INDEX:
		d.index_data = _blank(2)
		d.index_count = 3
	var mesh := rs.mesh_create()
	rs.mesh_add_surface(mesh, d)
	var mat := rs.material_create()
	rs.material_set_shader(mat, _shaders[p[0]].get_rid())
	rs.mesh_surface_set_material(mesh, 0, mat)
	_clay.append(mat)
	_clay.append(mesh)
	var base := mesh
	if how & MANY:
		base = rs.multimesh_create()
		rs.multimesh_set_mesh(base, mesh)
		rs.multimesh_allocate_data(base, 1, RenderingServer.MULTIMESH_TRANSFORM_3D, how & COLOR != 0, how & CUSTOM != 0)
		rs.multimesh_instance_set_transform(base, 0, Transform3D())
		_clay.append(base)
	var r := rs.instance_create2(base, find_world_3d().scenario)
	if how & SKIN:
		var bones := rs.skeleton_create()
		rs.skeleton_allocate_data(bones, 1)
		rs.instance_attach_skeleton(r, bones)
		_clay.append(bones)
	rs.instance_set_transform(r, Transform3D(Basis(), Vector3(0, 0, -4)))
	rs.instance_set_layer_mask(r, HIDDEN)
	_clay.append(r)
	_grains.append(r)


func _put(g: GeometryInstance3D) -> void:
	g.layers = HIDDEN
	g.position.z = -4.0
	add_child(g)
	_things.append(g)
	_grains.append(g.get_instance())


func _blank(stride: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(stride * 3)
	return b


func _clear() -> void:
	_clay.reverse()                       # what is made of something goes before it
	for r in _clay:
		RenderingServer.free_rid(r)
	for t in _things:
		t.queue_free()
	_grains.clear()
	_loads.clear()
	_clay.clear()
	_things.clear()
