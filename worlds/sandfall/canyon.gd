extends Node3D
## The red canyon. Sand runs down it in five streams, out of the ground and into it again, as a river would. Slabs of stone lie on it
## that sink two seconds after they are stepped on and come back three seconds later. On the banks between hang five bells:
## when all have rung, the hall at the end has heard. Who steps into the sand has a moment to jump out of it again; then it carries
## them back to the bank they came from. Who falls in twice in the same place finds a stone more in every wide gap, all of them hold
## twice as long, and from then on the sand sets one down on the last stone one stood on. That stays so when the game is closed.

signal rung(n: int)                   ## how many bells have rung now

const BANK := 17.0                    ## metres of firm ground on either side of a bell
const SILL := 141.0                   ## the first stream begins above the step at the canyon's mouth
const DEEP := 1.25                    ## of the running sand
const HALF := 6.4                     ## half its width; the walls hide the rest
const KNEE := 0.6                     ## sand one can still wade out of; deeper, it takes one along
const OVER := 0.32                    ## how far a slab stands above the sand
const SLAB := Vector3(3.2, 0.55, 2.4)
const WIDE := 1.35                    ## and so much larger each of them is, along and across
const HOLDS := 2.0
const AWAY := 3.0
const MERCY := 0.55                   ## seconds in the sand from one firm place to the next before it takes one along
const ROWS: Array[String] = ["....", "..-...", ".-..-", "...-..", "-..-."]   ## from slab to slab: a jump, or a gap that wants a dash as well
const LONG := 9.7


class Slab:
	var body: AnimatableBody3D
	var home: Vector3
	var yaw := 0.0
	var state := 0                    ## 0 waits, 1 trembles, 2 sinks, 3 is away, 4 comes back
	var t := 0.0
	var y := 0.0


var world: World
var bells := {}                       ## number of the bank 1..5 -> true

var _line: Curve3D
var _bank: Array[float] = []          ## metres along the canyon of the six banks
var _from: Array[float] = []          ## where each stream of sand begins and ends
var _to: Array[float] = []
var _slabs: Array = []                ## of each stream, Array[Slab]
var _hangs: Array[Node3D] = []        ## the bells
var _swing: PackedFloat32Array = []
var _banks: Array[Vector3] = []       ## the middle of each bank
var _swept := false
var _sunk := 0.0                      ## seconds in the sand since the last firm place
var _last: Slab                       ## the slab one stood on last
var _falls: Array[int] = [0, 0, 0, 0, 0]
var _raft: Node3D
var _here := -1                       ## the stream one is at
var _firm := false                    ## one stands on a slab that has not sunk yet, even where the sand laps over its edge
var _puff := 0.0


func setup(w: World, rung_before: Dictionary) -> void:
	world = w
	bells = rung_before
	_line = Curve3D.new()
	_line.bake_interval = 0.5
	var p: PackedVector3Array = w.land.lines.canyon
	for i in range(0, p.size(), 3):
		_line.add_point(Vector3(p[i].x, w.land.y_at(p[i].x, p[i].z), p[i].z))
	for i in range(1, 7):
		var q := w.place("canyon_%d" % i)
		_bank.append(_line.get_closest_offset(q))
	var sand := ShaderMaterial.new()
	sand.shader = load("res://shaders/sandfall_story_river.gdshader")
	for i in 5:
		_from.append(_bank[i] + BANK if i else SILL)
		_to.append(_bank[i + 1] - BANK)
		var m := MeshInstance3D.new()
		m.mesh = _stream(i)
		m.material_override = sand
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_lay_slabs(i)
		if Game.has("story", "sandfall.stones_%d" % (i + 1)):
			_falls[i] = 2
			_fill_gaps(i)
		_hang_bell(i + 1)
	for i in 6:
		_banks.append(_on(_bank[i], 0.0))
	_raft = Node3D.new()
	add_child(_raft)


func bank(i: int) -> Vector3:
	return _banks[clampi(i, 0, 5)]


func bell(i: int) -> Vector3:
	return _hangs[clampi(i, 1, 5) - 1].global_position


## The first bell that has not rung, 0 when all have.
func next() -> int:
	for i in range(1, 6):
		if not bells.has(i):
			return i
	return 0


## The way of the slabs of one stream, bank to bank, for the wisp and for glimmers.
func steps(i: int) -> PackedVector3Array:
	var out := PackedVector3Array([_on(_from[i] - 0.5, 0.0)])
	for s: Slab in _slabs[i]:
		out.append(s.home)
	out.append(_on(_to[i] + 0.5, 0.0))
	return out


## Which stream is at this place, or -1.
func stream_at(p: Vector3) -> int:
	if Vector2(p.x - 320.0, p.z + 80.0).length() > 260.0:
		return -1
	var s := _line.get_closest_offset(p)
	if _flat(_line.sample_baked(s) - p).length() > HALF + 3.0:
		return -1
	for i in 5:
		if s > _from[i] - 6.0 and s < _to[i] + 6.0:
			return i
	return -1


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## A place on the canyon's line, side metres to its right.
func _on(s: float, side: float) -> Vector3:
	var a := _line.sample_baked(s, true)
	if side == 0.0:
		return a
	var along := _flat(_line.sample_baked(s + 1.0, true) - _line.sample_baked(s - 1.0, true)).normalized()
	return a + Vector3(-along.z, 0, along.x) * side


## Height of the running sand above the ground, s metres along.
func _depth(i: int, s: float) -> float:
	return DEEP * smoothstep(_from[i] - 1.0, _from[i] + 8.0, s) * smoothstep(_to[i] + 1.0, _to[i] - 8.0, s) - 0.25


func _stream(i: int) -> ArrayMesh:
	const ACROSS := 10
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var a := _from[i] - 2.0
	var n := ceili((_to[i] - _from[i] + 4.0) / 1.5)
	for k in n + 1:
		var s := a + (_to[i] - _from[i] + 4.0) * k / n
		var y := _line.sample_baked(s, true).y + _depth(i, s)
		for j in ACROSS + 1:
			var x := HALF * (2.0 * j / ACROSS - 1.0)
			var p := _on(s, x)
			v.append(Vector3(p.x, y + 0.10 * (1.0 - absf(x) / HALF), p.z))
			uv.append(Vector2(x, s))
	for k in n:
		for j in ACROSS:
			var q := k * (ACROSS + 1) + j
			idx.append_array([q, q + ACROSS + 1, q + 1, q + 1, q + ACROSS + 1, q + ACROSS + 2])
	return Quads.from_arrays(v, idx, {Mesh.ARRAY_TEX_UV: uv})


func _lay_slabs(i: int) -> void:
	var row: Array[Slab] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + i
	var gaps := ROWS[i]
	var far := gaps.count("-")
	var step_ := (_to[i] - _from[i] - 10.0 - LONG * far) / (gaps.length() - far)
	var s := _from[i] + 5.0
	for k in gaps.length() + 1:
		var side := 1.5 * (1.0 if (k + i) % 2 else -1.0) * rng.randf_range(0.4, 1.0)
		row.append(_slab(i, s, side, rng.randf_range(-0.16, 0.16)))
		if k < gaps.length():
			s += LONG if gaps[k] == "-" else step_
	_slabs.append(row)


## One slab, s metres along the canyon.
func _slab(i: int, s: float, side: float, skew: float) -> Slab:
	var b := Slab.new()
	b.home = _on(s, side)
	b.home.y = _line.sample_baked(s, true).y + _depth(i, s) + 0.1 + OVER
	var ahead := _on(s + 1.0, side) - _on(s - 1.0, side)
	b.yaw = atan2(ahead.x, ahead.z) + skew + PI * 0.5
	b.body = _slab_body()
	b.body.position = b.home
	b.body.rotation.y = b.yaw
	add_child(b.body)
	return b


## A stone comes up in the middle of every wide gap, and from now on belongs there.
func _help(i: int) -> void:
	var new := _fill_gaps(i)
	for b in new:
		b.state = 4
		b.y = -1.7
		Fx.burst("dust", b.home, {size = 1.2, color = Color(0.72, 0.50, 0.36, 0.7)})
	Game.note("story", "sandfall.stones_%d" % (i + 1), Vector3.INF, 0)
	if new:                               # the first stream has no wide gaps: there they only hold longer
		Ui.toast("sandfall.toast.slabs")


func _fill_gaps(i: int) -> Array[Slab]:
	var row: Array[Slab] = _slabs[i]
	var new: Array[Slab] = []
	for k in range(ROWS[i].length() - 1, -1, -1):
		if ROWS[i][k] == "-":
			var s := (_line.get_closest_offset(row[k].home) + _line.get_closest_offset(row[k + 1].home)) * 0.5
			var b := _slab(i, s, 0.0, 0.1)
			row.insert(k + 1, b)
			new.append(b)
	return new


func _slab_body() -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SLAB.x * WIDE, SLAB.y, SLAB.z * WIDE)
	c.shape = box
	c.position.y = -SLAB.y * 0.5
	b.add_child(c)
	if PropData.exists("canyon_slab"):
		var stone := Prop.make("canyon_slab", false)
		stone.scale = Vector3(WIDE, 1.0, WIDE)
		b.add_child(stone)
	else:
		var m := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = box.size
		m.mesh = cube
		m.position.y = -SLAB.y * 0.5
		m.material_override = Mats.of("sandstone")
		b.add_child(m)
	return b


## A bell in its frame beside the way.
func _hang_bell(i: int) -> void:
	var p := _on(_bank[i], 2.6)
	var q := _on(_bank[i], -2.6)
	p.y = world.land.y_at(p.x, p.z)
	q.y = world.land.y_at(q.x, q.z)
	p = p if p.y < q.y else q             # not up on the wall
	var ahead := _on(_bank[i] + 1.0, 0.0) - _on(_bank[i] - 1.0, 0.0)
	var yaw := atan2(-ahead.x, -ahead.z)
	var frame := Prop.make("bell_frame", false)
	frame.position = p
	frame.rotation.y = yaw
	add_child(frame)
	var b := Node3D.new()
	b.position = frame.data.marks.bell.origin
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it swings in _process
	frame.add_child(b)
	var bronze := Prop.make("bell", false) if PropData.exists("bell") else Prop.stand_in("bell")
	bronze.scale = Vector3.ONE * 1.5
	b.add_child(bronze)
	_hangs.append(b)
	_swing.append(0.0)


## Called every frame by the story.
func step(dt: float) -> void:
	for i in 5:
		if _swing[i] > 0.01:
			_swing[i] *= exp(-dt * 0.9)
			_hangs[i].rotation.x = sin(Sky3D.clock * 5.2) * 0.5 * _swing[i]


## Slabs under the feet, bells beside the way, and the sand that takes one along.
func _physics_process(dt: float) -> void:
	var p := world.player if world else null
	if p == null or _swept:
		return
	var at := p.global_position
	_here = stream_at(at)
	_firm = false
	for i in 5:
		_move_slabs(i, dt, at, i == _here and p.is_on_floor())
	for i in range(1, 6):
		if at.distance_to(_banks[i]) < 7.0 and _swing[i - 1] < 0.15 and p.velocity.length() > 1.0:
			_ring(i)
	if _firm or _here < 0:
		_sunk = 0.0
	if _here < 0:
		_last = null
	if _here >= 0 and not _firm and p.mode != Player.Mode.RIDE and not p.held:
		var s := _line.get_closest_offset(at)
		if _depth(_here, s) <= KNEE:
			if p.is_on_floor():
				_sunk = 0.0
		elif at.y < _line.sample_baked(s).y + _depth(_here, s) + 0.02 and at.y > _line.sample_baked(s).y - 3.0:
			_sunk += dt
			if _sunk > MERCY:
				_sweep(p, _here, s)


func _ring(i: int) -> void:
	_swing[i - 1] = 1.0
	Sound.note("n_bell", (i - 1) * 2, bell(i), 3.0)
	if bells.has(i):
		return
	bells[i] = true
	Fx.ring(world.land.ground(bell(i).x, bell(i).z) + Vector3.UP * 0.2, 9.0, Color(1.0, 0.74, 0.42), 1.4)
	Fx.burst("light", bell(i), {size = 1.4})
	Game.note("story", "sandfall.bell_%d" % i, bell(i), 12)
	rung.emit(bells.size())


## Each slab of a stream: does one stand on it, and what does it do?
func _move_slabs(i: int, dt: float, at: Vector3, stands: bool) -> void:
	for b: Slab in _slabs[i]:
		var on := b.state < 2 and stands and _bears(b, at)
		if on:
			_firm = true
			_last = b
		_move_slab(i, b, dt, on)


func _move_slab(i: int, b: Slab, dt: float, on: bool) -> void:
	if b.state == 0:
		if on:
			b.state = 1
			b.t = 0.0
			Sound.play("stone_turn", b.home, -8.0, 1.25)
			Fx.burst("dust", b.home, {size = 0.7, color = Color(0.72, 0.50, 0.36, 0.7)})
		return
	b.t += dt
	match b.state:
		1:
			b.y = -0.05 + 0.025 * sin(b.t * 46.0)
			if b.t > HOLDS * (2.0 if _falls[i] > 1 else 1.0):
				b.state = 2
				b.t = 0.0
				Sound.play("step_sand_2", b.home, 2.0, 0.6)
		2:
			b.y = -2.4 * b.t * b.t - 0.3 * b.t
			if b.y < -1.7:
				b.state = 3
				b.t = 0.0
		3:
			if b.t > AWAY - 1.2:
				b.state = 4
				b.t = 0.0
				Fx.burst("dust", b.home, {size = 0.8, color = Color(0.72, 0.50, 0.36, 0.7)})
		4:
			b.y = lerpf(-1.7, 0.0, smoothstep(0.0, 1.0, b.t / 0.9))
			if b.t > 0.9:
				b.state = 0
				b.y = 0.0
	b.body.position.y = b.home.y + b.y


## Do these feet stand on it?
func _bears(b: Slab, at: Vector3) -> bool:
	var q := (at - b.home).rotated(Vector3.UP, -b.yaw)
	return absf(at.y - b.home.y) < 0.35 and absf(q.x) < SLAB.x * WIDE * 0.5 + 0.3 and absf(q.z) < SLAB.z * WIDE * 0.5 + 0.3


## Up to the waist in it, turning slowly, back to the bank below, or to the last slab for those who have a hard time here.
func _sweep(p: Player, i: int, s: float) -> void:
	_swept = true
	_sunk = 0.0
	var stone: Slab = _last if _falls[i] >= 2 and not bells.has(i + 1) and _last in _slabs[i] and _last.home.distance_to(p.global_position) < 16.0 else null
	var end := _line.get_closest_offset(stone.home) if stone else _from[i] - 5.0
	var beside := (stone.home - _on(end, 0.0)).dot(_on(end, 1.0) - _on(end, 0.0)) if stone else 0.0
	if stone and stone.state in [2, 3]:
		stone.state = 4
		stone.t = 0.0
	var side := clampf((p.global_position - _on(s, 0.0)).dot((_on(s, 1.0) - _on(s, 0.0))), -2.6, 2.6)
	var aside := _flat(p.global_position - _on(s, side))      # where the stream is wider than that
	var yaw := p.rotation.y
	_raft.global_transform = Transform3D(Basis(Vector3.UP, yaw), p.global_position)
	_raft.reset_physics_interpolation()
	Sound.play("step_sand_1", p.global_position, 6.0, 0.55)
	Fx.burst("sand", p.global_position + Vector3.UP * 0.4, {size = 1.6, speed = 1.2})
	p.ride(_raft)
	p.figure.state = "swim"
	var long := absf(s - end)
	var secs := clampf(long / 24.0, 0.5, 1.9)
	var y0 := p.global_position.y
	var t := 0.0
	while t < 1.0 and is_inside_tree() and p.mode == Player.Mode.RIDE:
		await World.frame(true)
		if not is_inside_tree():
			return
		var dt := get_physics_process_delta_time()
		t = minf(1.0, t + dt / secs)
		var k := lerpf(t, smoothstep(0.0, 1.0, t), 0.6)
		var here := lerpf(s, end, k)
		var q := _on(here, lerpf(side, beside, k))
		var sink := _line.sample_baked(here, true).y + maxf(_depth(i, here) - 0.7, 0.05)
		q += aside * (1.0 - smoothstep(0.0, 0.5, t))
		q.y = lerpf(y0, sink, smoothstep(0.0, 0.25, t))
		if stone:
			for b: Slab in _slabs[i]:
				_move_slab(i, b, dt, false)
			q.y = lerpf(q.y, stone.home.y, smoothstep(0.7, 1.0, t))
		_raft.global_transform = Transform3D(Basis(Vector3.UP, yaw + t * 2.4), q)
		_puff -= dt
		if _puff < 0.0:
			_puff = 0.12
			Fx.burst("dust", q + Vector3.UP * 0.8, {size = 0.8, color = Color(0.78, 0.56, 0.40, 0.6)})
	p.ride(null)
	var foot := _on(end, beside)
	var ahead := _on(end + 5.0, 0.0)
	if stone:
		stone.state = 0
		stone.y = 0.0
		stone.body.position.y = stone.home.y
		foot.y = stone.home.y
	else:
		foot = world.land.ground(foot.x, foot.z)
	p.warp(foot + Vector3.UP * 0.1, World.toward(foot, ahead), false)
	p.cam.face(ahead + Vector3.UP, 0.9)
	Sound.play("land_1", foot, -4.0)
	_swept = false
	if not bells.has(i + 1):
		_falls[i] += 1
		if _falls[i] == 1:
			Ui.toast(World.winged("sandfall.toast.leap"))
		if _falls[i] == 2:
			_help(i)
