extends Node3D
## The gear slope: seven flat steps in the mountain, and between them machines that carry one up. Three blocks of ice hold them still.
## Melt one and its group turns, and its sound joins the others: a lift on a screw; a stair of wheels and two lifts; a jet of steam
## and the great wheel. The trail goes the long way round, so nobody can be left behind; and who has fallen twice from the same step,
## or once from further up, finds steam rising there that carries an umbrella up. It also comes to whoever lies below a step, or has
## been thrown off to where only the long way leads back.

signal freed(group: int)
signal started                       ## the lever at the top has been pulled

const Thaw := preload("res://worlds/clockmoon/thaw.gd")
## Where one leaves each step (its eastern half), and where one lands on the next (its western half).
const FROM: Array[Vector2] = [Vector2(199, -87.5), Vector2(232, -83), Vector2(264.8, -100), Vector2(296.8, -95.3), Vector2(330.8, -113.5), Vector2(360, -109)]
const TO: Array[Vector2] = [Vector2(216.8, -79), Vector2(248.4, -102), Vector2(283.3, -90.5), Vector2(314.5, -114.7), Vector2(345.3, -102.7), Vector2(378.5, -129.3)]
const GROUP: Array[int] = [0, 1, 1, 1, 2, 2]         ## which ice holds the machine above each step
const PATIENCE := 75.0                ## seconds after which the steam comes anyway
const LYING := 6.0                   ## seconds below a step after which steam comes to where one is
const OVER := Vector2(3.6, 7.0)      ## metres above a step at which that steam lets go: close by, and from far off
const LONG := 90.0                   ## metres of way back that nobody has to walk
const LOCK: Array[Vector2] = [Vector2(199.5, -78.5), Vector2(231.5, -75.5), Vector2(296.6, -89.8)]
const LOCK_STEP: Array[int] = [0, 1, 3]              ## the step each ice stands on
const BACK: Array[Vector2] = [Vector2(199, -87.5), Vector2(230.6, -77.6), Vector2(262, -104), Vector2.ZERO, Vector2(331, -121.8), Vector2(363.4, -106.4)]     ## where one gets up onto each step from its cutting
const TREAD := 0.26                  ## top of a wheel above its middle
const BEAT := 0.5
const NEAR := 120.0                  ## metres within which the works can be heard
const RADIUS := 7.75                 ## of the great wheel's hanging boards
const TICK := 3.6                    ## seconds the great wheel takes for a sixth of a turn, with a rest at its end
const MOVES := 0.42                  ## how much of them it moves


## A lying wheel one can stand on.
class Wheel extends AnimatableBody3D:
	var spin := 0.4
	var r := 4.4
	var home := Vector3.ZERO
	var rise := 0.0                    ## metres it climbs on its screw when somebody stands on it; 0 for one that stays
	var up := 0.0
	var wait := 0.0
	var angle := 0.0
	var turning := 0.0                 ## 0 still, 1 at its pace
	var over := false                  ## it hangs over somebody: it comes down round them and takes them along

	func _init(at: Vector3, big: bool, way: float) -> void:
		home = at
		position = at
		spin = way
		collision_layer = 2
		collision_mask = 0
		r = 4.4 if big else 2.95
		var model := "gear_big" if big else "gear_mid"
		var p := Prop.make(model, false) if PropData.exists(model) else Prop.stand_in(model)
		add_child(p)
		var c := CollisionShape3D.new()
		var k := CylinderShape3D.new()
		k.radius = r
		k.height = 0.5
		c.shape = k
		c.position.y = TREAD - 0.25
		add_child(c)

	func step(delta: float, on: bool, who: Player) -> void:
		turning = move_toward(turning, 1.0 if on else 0.0, delta * 0.5)
		if turning <= 0.0:
			return
		var fast := 1.0
		if rise > 0.0:
			var d := who.global_position - position
			var off := Vector2(d.x, d.z).length()
			var aboard := off < r + 0.2 and d.y > 0.0 and d.y < 2.5
			wait = 0.0 if aboard else wait + delta
			var to := rise if aboard else (up if wait < 4.0 else 0.0)
			var was := up
			up = move_toward(up, to, delta * turning * 2.6 * clampf(minf(absf(up - to), minf(up, rise - up) + 0.25) * 0.9, 0.12, 1.0))
			fast = 1.0 + absf(up - was) / delta * 0.35
			if over and up <= 0.0 and off < r and d.y < TREAD:
				who.global_position.y = home.y + TREAD + 0.02
			over = up > 0.0 and to < up and off < r + 0.3 and d.y < 0.1 and d.y > -up - 1.0
			collision_layer = 0 if over else 2
		angle = fmod(angle + spin * fast * turning * delta, TAU)
		transform = Transform3D(Basis(Vector3.UP, angle), home + Vector3.UP * up)


var ice: Array[Thaw] = []
var pulled := false
var lever: Prop

var _step_y: PackedFloat32Array = []
var _on: Array[bool] = [false, false, false]
var _wheels: Array[Array] = []       ## per step
var _bridges: Array[Wheel] = []
var _tick := 0.0
var _drive: Array[Prop] = []         ## the standing wheel each ice holds
var _drive_turn := PackedFloat32Array([0, 0, 0])
var _steam: Updraft
var _air: Array[Updraft] = [null, null, null, null, null, null]     ## steam that helps, per step
var out: Updraft                     ## steam that has come to somebody below a step
var out_to := 0                      ## and the step it brings one back to
var _lying := 0.0
var _best := -1                      ## the highest step stood on in this visit
var _falls := PackedInt32Array([0, 0, 0, 0, 0, 0])
var _long := PackedFloat32Array([0, 0, 0, 0, 0, 0])        ## seconds spent on a step whose machine goes
var _stood := -1                     ## the step somebody stood on last
var _climbing := false               ## and is on the way up from it
var _great: Node3D
var _boards: Array[AnimatableBody3D] = []
var _hub := Vector3.ZERO
var _hub_yaw := 0.0
var _turn := 0.0                     ## sixths of a turn of the great wheel
var _seen := 0                       ## what has been shown to somebody it carries: 1 the way up, 2 the way on
var _aboard := 0.0                   ## seconds somebody has stood still on one of its boards
var _beat := 0.0
var _count := 0
var _world: World


## free: how many groups were going before this visit.
func setup(w: World, free: Array[bool], lever_pulled: bool) -> void:
	_world = w
	pulled = lever_pulled
	for i in 6:
		_step_y.append(w.land.y_at(FROM[i].x, FROM[i].y))
	_step_y.append(w.land.y_at(TO[5].x, TO[5].y))
	for i in 6:
		_wheels.append([])
		_bridge(i)
	_lift(0, 7.6, 0.0, true, 0.0, 16.0)
	_stair(1)
	_lift(2, 7.2, -4.2, false, 0.0, 8.2)
	_lift(2, 10.8, 2.7, true, 7.8, 8.6)
	_vent(3)
	_way_out(3, Vector3(289.6, 64.3, -95.0))
	_way_out(3, Vector3(308.6, 59.7, -94.6))
	_lift(4, 4.6, 0.0, true, 0.0, 16.0)
	_great_wheel(5)
	_base(Vector3(377.4, _step_y[5] - 2.7, -109.0), 3.4)      # over a cleft too steep to climb out of
	for g in 3:
		_lock(g, free[g])
	for g in 3:
		_on[g] = free[g]
	_steam.on = _on[2]
	_steam.visible = _on[2]


func going(group: int) -> bool:
	return _on[group]


func all_going() -> bool:
	return _on[0] and _on[1] and _on[2]


## On which step somebody stands, 0..6, the cutting through it and the gap behind it included; -1 below them all.
func step_of(p: Vector3) -> int:
	for i in range(6, -1, -1):
		var edge := TO[i - 1].x if i > 0 else 180.0
		if p.x > edge - 3.5 and p.y > _step_y[i] - (14.0 if p.x > edge + 2.0 else 1.6):
			return i
	return -1


func step_at(i: int) -> Vector3:
	return Vector3(FROM[i].x, _step_y[i], FROM[i].y)


## Where one lands above step i.
func landing(i: int) -> Vector3:
	return Vector3(TO[i].x, _step_y[i + 1], TO[i].y)


## The first ice that still holds, or -1.
func next_ice() -> int:
	for g in 3:
		if not _on[g]:
			return g
	return -1


## What carries one up from step i: where to stand first.
func foot(i: int) -> Vector3:
	if _air[i]:
		return _air[i].position
	match i:
		3: return Vector3(_steam.position.x, _step_y[3], _steam.position.z)
		5: return _board_home(0)
	return _wheels[i][0].home + Vector3.UP * TREAD


## Where somebody gets back up onto step i from the cutting through it: over the snow, or on the nearer of the wheels that lie there.
func way_back(i: int, from: Vector3) -> Vector3:
	if i != 3:
		return Vector3(BACK[i].x, _step_y[i], BACK[i].y)
	var a: Vector3 = _wheels[3][0].position
	var b: Vector3 = _wheels[3][1].position
	return (a if from.distance_to(a) < from.distance_to(b) else b) + Vector3.UP * TREAD


## Lies the great jet of steam nearer to somebody in the cutting behind step 3 than the wheels? It rises from the ground there.
func by_steam(p: Vector3) -> bool:
	return _on[2] and p.x > 296.0 and p.x < 316.0 and p.y > _steam.position.y - 4.0


func steam_foot() -> Vector3:
	return _steam.position


## Does steam help up from step i?
func helped(i: int) -> bool:
	return _air[i] != null


## ------------------------------------------------------------------ building

func _along(i: int, far: float, aside := 0.0) -> Vector3:
	var d := (TO[i] - FROM[i]).normalized()
	var q := FROM[i] + d * far + Vector2(-d.y, d.x) * aside
	return Vector3(q.x, _step_y[i], q.y)


func _add_wheel(i: int, at: Vector3, big: bool, spin: float) -> Wheel:
	var w := Wheel.new(at, big, spin)
	add_child(w)
	_wheels[i].append(w)
	return w


func _axle(at: Vector3, deep: float) -> void:
	for k in maxi(1, ceili(deep / 4.0)):
		_put("gear_axle", at - Vector3.UP * 4.0 * k, 0.0, 1.0, false)


func _put(model: String, at: Vector3, yaw := 0.0, size := 1.0, solid := true) -> Prop:
	var p := Prop.make(model, solid) if PropData.exists(model) else Prop.stand_in(model)
	p.position = at
	p.rotation.y = yaw
	p.scale = Vector3.ONE * size
	add_child(p)
	return p


func _lift(i: int, far: float, aside: float, big: bool, from: float, rise: float) -> void:
	var at := _along(i, far, aside) + Vector3.UP * (from + 0.05)
	var w := _add_wheel(i, at, big, 0.30 if big else -0.42)
	w.rise = rise
	if from == 0.0:
		_base(at + Vector3.DOWN * 0.34, w.r)
	_axle(at + Vector3.UP * (rise + 0.8), rise + from + 6.0)


## A wheel in the cutting itself: whoever has fallen in is brought back up to the step.
func _way_out(i: int, at: Vector3) -> void:
	var w := _add_wheel(i, at, false, 0.36)
	w.rise = _step_y[i] - at.y + 0.04
	_axle(at + Vector3.DOWN * 0.3, 3.0)


## A drum of stone and brass a lift comes down on, so that nobody gets under it.
func _base(top: Vector3, r: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = top + Vector3.DOWN * 4.0
	var c := CollisionShape3D.new()
	var k := CylinderShape3D.new()
	k.radius = r
	k.height = 8.0
	c.shape = k
	body.add_child(c)
	add_child(body)
	_put("works_drum", top, 0.4, r / 4.4, false)


## Nine wheels on three tall shafts, each a little higher than the last: a stair that turns.
func _stair(i: int) -> void:
	const SHAFT: Array[Vector2] = [Vector2(6.2, -3.05), Vector2(6.2, 3.05), Vector2(11.4, 0.0)]
	for k in 9:
		var c := SHAFT[k % 3]
		_add_wheel(i, _along(i, c.x, c.y) + Vector3.UP * (0.15 + k * 1.72), false, 0.34 if k % 2 == 0 else -0.34)
	for k in 3:
		_axle(_along(i, SHAFT[k].x, SHAFT[k].y) + Vector3.UP * (12.6 + k * 1.72), 16.0)


## A wheel over the cutting where the trail goes through a step.
func _bridge(i: int) -> void:
	var line: PackedVector3Array = _world.land.lines.gears
	var mid := _world.place("gears_%d" % (i + 1))
	var best := Vector3.INF
	for q in line:
		if Vector2(q.x - mid.x, q.z - mid.z).length() < 16.0 and (best == Vector3.INF or absf(q.y - (_step_y[i] - 4.4)) < absf(best.y - (_step_y[i] - 4.4))):
			best = q
	var w := Wheel.new(Vector3(best.x, _step_y[i] + 0.04, best.z), true, 0.22 if i % 2 else -0.22)
	add_child(w)
	_bridges.append(w)


func _vent(i: int) -> void:
	var at := _along(i, 9.5)
	at.y = _world.land.y_at(at.x, at.z)
	_put("gear_axle", at + Vector3.DOWN * 0.7, 0.0, 1.7)
	_steam = _world.updraft(at, 5.0, 56.0, 13.0)
	_steam.tint = Color(0.90, 0.95, 1.0)


func _great_wheel(i: int) -> void:
	_hub = _along(i, 8.2) + Vector3.UP * (RADIUS + 0.42)
	var d := TO[i] - FROM[i]
	_hub_yaw = atan2(-d.x, -d.y)
	_great = Node3D.new()
	_great.position = _hub
	_great.rotation.y = _hub_yaw
	add_child(_great)
	for z: float in [-1.75, 1.75]:
		var p := Prop.make("gear_wall", false) if PropData.exists("gear_wall") else Prop.stand_in("gear_wall")
		p.scale = Vector3(2.45, 2.45, 1.0)
		p.position.z = z
		_great.add_child(p)
	for k in 6:
		var b := AnimatableBody3D.new()
		b.collision_layer = 2
		b.collision_mask = 0
		b.add_child(slab(Vector3(3.6, 0.14, 2.9), Color(0.26, 0.18, 0.12), "wood"))
		for x: float in [-1.7, 1.7]:
			var rod := slab(Vector3(0.09, 3.0, 0.09), Color(0.12, 0.11, 0.10), "metal")
			rod.position = Vector3(x, 1.45, 0)
			rod.rotation.z = signf(x) * 0.5
			rod.position.x = x * 0.55
			b.add_child(rod)
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.6, 0.3, 2.9)
		c.shape = box
		c.position.y = -0.08
		b.add_child(c)
		b.transform = _board(k)
		add_child(b)
		_boards.append(b)
	# at the top a gallery leads over to the last step
	var from := _along(i, 10.4)
	var to := _along(i, 20.5)
	from.y = _step_y[6] + 0.02
	to.y = from.y
	_gallery(from, to)


## Boards on posts with a rail to either side.
func _gallery(a: Vector3, b: Vector3) -> void:
	var g := Node3D.new()
	g.position = a
	g.rotation.y = World.toward(a, b)
	add_child(g)
	var long := a.distance_to(b)
	var n := ceili(long / 0.42)
	for k in n:
		var s := slab(Vector3(2.5, 0.09, 0.38), Color(0.24, 0.18, 0.13) * (0.85 + 0.3 * fposmod(k * 0.618, 1.0)), "wood")
		s.position = Vector3(0.05 * sin(k * 2.3), -0.05, -(k + 0.5) * 0.42)
		g.add_child(s)
	for x: float in [-1.2, 1.2]:
		var rail := slab(Vector3(0.09, 0.09, long), Color(0.20, 0.15, 0.11), "wood")
		rail.position = Vector3(x, 0.95, -long * 0.5)
		g.add_child(rail)
		for k in 5:
			var at := Vector3(x, 0, -long * k / 4.0)
			var under := a + Basis(Vector3.UP, g.rotation.y) * at
			var deep := clampf(a.y - _world.land.y_at(under.x, under.z) + 0.5, 0.5, 18.0)
			var post := slab(Vector3(0.15, 1.0 + deep, 0.15), Color(0.17, 0.12, 0.09), "wood")
			post.position = at + Vector3.UP * (0.5 - deep * 0.5)
			g.add_child(post)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 0.3, long)
	c.shape = box
	c.position = Vector3(0, -0.15, -long * 0.5)
	body.add_child(c)
	g.add_child(body)
	_world.way.bridge(a, b, 1.1)


## A box in one of the game's own materials.
static func slab(size: Vector3, tint: Color, kind: String) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return tinted(box, tint, kind)


## A plain shape in one of the game's own materials.
static func tinted(shape: PrimitiveMesh, tint: Color, kind: String) -> MeshInstance3D:
	var a := shape.get_mesh_arrays()
	var c := PackedColorArray()
	c.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	c.fill(Color(sqrt(tint.r), sqrt(tint.g), sqrt(tint.b), 0.95))
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, Mats.of(kind))
	var i := MeshInstance3D.new()
	i.mesh = m
	return i


func _lock(g: int, free: bool) -> void:
	var at := Vector3(LOCK[g].x, _step_y[LOCK_STEP[g]], LOCK[g].y)
	var i := LOCK_STEP[g]
	var d := TO[i] - FROM[i]
	var p := _put("gear_wall", at, atan2(-d.x, -d.y), 1.0, false)
	_drive.append(p)
	var t := Thaw.new()
	t.position = at
	t.rotation.y = p.rotation.y
	add_child(t)
	t.freeze_in("chime_ice", 1.75, free)
	t.melted.connect(_free.bind(g))
	ice.append(t)


func _free(g: int) -> void:
	await get_tree().create_timer(0.7, false).timeout
	if not is_inside_tree():
		return
	_on[g] = true
	_steam.on = _on[2]
	_steam.visible = _on[2]
	Sound.play("lever", ice[g].global_position)
	Sound.play("stone_turn", ice[g].global_position, 2.0, 0.6)
	freed.emit(g)


## ------------------------------------------------------------------ falling

## Counts who was on the way up from a step and stands on it again, or in the cutting through it; and how long it takes.
func _mind(p: Player, delta: float) -> void:
	var y := p.global_position.y
	var i := step_of(p.global_position)
	if i in [0, 1, 2, 4, 5] and _on[GROUP[i]] and not p.held:
		_long[i] += delta
		if _long[i] > PATIENCE and not helped(i) and absf(y - _step_y[i]) < 3.0:
			_help(i)
	if not p.is_on_floor():
		return
	var below := i >= 1 and y < _step_y[i] - 1.5
	var beside := not below and _best > 0 and i >= 1 and i < 6 and y > _step_y[i] + 2.0 and on_land(p) \
			and minf(flat_to(p, TO[i - 1]), flat_to(p, FROM[i])) > 14.0
	_lying = _lying + delta if (below or beside) and not p.held else 0.0
	if _lying > LYING * (2.5 if i == 3 or beside else 1.0) and not is_instance_valid(out):      # one cutting has wheels that lead out
		if below or _far_from(p.global_position, step_at(i)):
			_lift_out(mini(maxi(i, _best if beside else i), 6), p.global_position)
		else:
			_lying = -20.0                      # a way leads back, and it is not long
	elif is_instance_valid(out) and (not below and not beside or p.global_position.distance_to(out.position) > 25.0):
		var gone := out
		out = null
		gone.on = false
		get_tree().create_timer(1.6, false).timeout.connect(gone.queue_free)
	if i >= 0 and absf(y - _step_y[i]) < 1.0:
		_best = maxi(_best, i)
		if i < _best and i in [0, 1, 2, 4, 5] and _on[GROUP[i]] and not helped(i):
			_help(i)
	if i >= 0 and i == _stood and i < 6 and _on[GROUP[i]]:
		if y > _step_y[i] + 1.4:
			_climbing = true
		elif y < _step_y[i] - 1.5 or _climbing and y < _step_y[i] + 1.0:
			_climbing = false
			_stood = -1
			_falls[i] += 1
			if _falls[i] >= 2 and i != 3 and not helped(i):
				_help(i)
	elif i >= 0 and absf(y - _step_y[i]) < 1.0:
		_climbing = false
		_stood = i


## Does somebody stand on the ground itself, not on a wheel, a board or the gallery?
func on_land(p: Player) -> bool:
	return p.is_on_floor() and absf(p.global_position.y - _world.land.y_at(p.global_position.x, p.global_position.z)) < 1.0


static func flat_to(p: Player, at: Vector2) -> float:
	return Vector2(p.global_position.x, p.global_position.z).distance_to(at)


func _far_from(a: Vector3, b: Vector3) -> bool:
	var line := _world.way.walk(a, b)
	if line.is_empty() or line[-1].distance_to(b) > 8.0:
		return true
	var long := 0.0
	for k in range(1, line.size()):
		long += line[k - 1].distance_to(line[k])
	return long > LONG


## Steam finds a way through the snow behind the machine, and carries one past it.
func _help(i: int) -> void:
	var at := _along(i, -3.5)
	at.y = _world.land.y_at(at.x, at.z)
	_air[i] = _world.updraft(at, 3.2, 27.0, 12.0)
	_air[i].tint = _steam.tint
	Sound.play("gale", at)
	Fx.burst("mist", at)
	Ui.toast(World.winged("clockmoon.toast.steam"))


## Where one stands again once the steam has brought one back.
func back_at() -> Vector3:
	return landing(5) if out_to >= 6 else step_at(maxi(out_to, 1))


## And below step i: beside somebody who lies there, where nothing hangs overhead, and up past its edge.
func _lift_out(i: int, from: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var best := from
	for k in 17:
		var at := from + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0) * (0.0 if k == 0 else (3.5 if k < 9 else 6.5))
		at.y = _world.land.y_at(at.x, at.z)
		if absf(at.y - from.y) < 2.5 and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, Vector3(at.x, _step_y[i] + 6.0, at.z), 3)).is_empty():
			best = at
			break
	_lying = 0.0
	out_to = i
	var over := lerpf(OVER.x, OVER.y, smoothstep(12.0, 30.0, Vector2(best.x, best.z).distance_to(Vector2(back_at().x, back_at().z))))
	out = _world.updraft(best, 3.2, (back_at().y + over - best.y) / 0.95, 12.0)
	out.tint = _steam.tint
	Sound.play("gale", best)
	Fx.burst("mist", best)
	Ui.toast(World.winged("clockmoon.toast.steam"))


## ------------------------------------------------------------------ turning

## Where board k hangs now, or at its rest at the bottom.
func _board(k: int) -> Transform3D:
	var a := (k + _turn) * TAU / 6.0
	return Transform3D(Basis(Vector3.UP, _hub_yaw), _hub + Basis(Vector3.UP, _hub_yaw) * Vector3(sin(a) * RADIUS, -cos(a) * RADIUS, 0))


func _board_home(_k: int) -> Vector3:
	return _hub + Vector3.DOWN * RADIUS


## Does the great wheel stand still just now, with a board at the bottom?
func resting() -> bool:
	return fposmod(_turn, 1.0) < 0.02 or fposmod(_turn, 1.0) > 0.98


func _physics_process(delta: float) -> void:
	var p := _world.player
	if p == null:
		return
	var far := p.global_position.distance_to(_along(2, 0.0))
	if far > 420.0:
		return
	_mind(p, delta)
	for i in 6:
		for w: Wheel in _wheels[i]:
			w.step(delta, _on[GROUP[i]] or i == 3, p)      # the way out of a cutting is never frozen
		_bridges[i].step(delta, _on[0 if i < 1 else (1 if i < 3 else 2)], p)
	for g in 3:
		_drive_turn[g] = move_toward(_drive_turn[g], 1.0 if _on[g] else 0.0, delta * 0.4)
		if _drive_turn[g] > 0.0:
			_drive[g].rotation.z += _drive_turn[g] * 0.55 * delta
	if _on[2]:
		# like a clock: a step, and a rest
		_clock(delta)


func _clock(delta: float) -> void:
	var was := _tick
	_tick = fmod(_tick + delta / TICK, 6.0)
	if floori(was) != floori(_tick) and _world.player.global_position.distance_to(_hub) < 60.0:
		Sound.play("lever", _hub, -6.0, 0.7)
	_turn = floorf(_tick) + smoothstep(0.0, 1.0, clampf(fmod(_tick, 1.0) / MOVES, 0.0, 1.0))
	_great.rotation = Vector3(0, _hub_yaw, 0)
	_great.rotate_object_local(Vector3.BACK, _turn * TAU / 6.0)
	for k in 6:
		_boards[k].transform = _board(k)
	_look_in(_world.player, delta)


## Two rims turn to either side of whoever stands on a board, and from behind the nearer one hides everything. So the camera comes round
## and looks in from outside, between them, and near the top along the gallery. Hands that walk are left alone.
func _look_in(p: Player, delta: float) -> void:
	var high := -INF
	if p.is_on_floor() and p.global_position.distance_to(_hub) < RADIUS + 4.0:
		for b in _boards:
			var on := b.global_transform.affine_inverse() * p.global_position
			if absf(on.x) < 1.9 and absf(on.z) < 1.6 and absf(on.y) < 0.6:
				high = (b.global_position.y - _hub.y) / RADIUS
	if high == -INF:
		_aboard = 0.0
		_seen = 0
		return
	_aboard = _aboard + delta if Keys.move().length() < 0.1 and not p.held else 0.0
	if _aboard < 0.3:
		return
	if _seen == 0 and high < 0.4:
		_seen = 1
		p.cam.face(p.global_position + Basis(Vector3.UP, _hub_yaw) * Vector3(-9.6, 1, -2.9), 1.4)      # a little past the rod it hangs on
	elif _seen < 2 and high > 0.6:
		_seen = 2
		p.cam.face(p.global_position + Basis(Vector3.UP, _hub_yaw) * Vector3(0, 1, -10), 1.3)


## The sound of it: each group has its own beat, and they fit.
func _process(delta: float) -> void:
	if not (_on[0] or _on[1] or _on[2]) or _world.player == null:
		return
	_beat += delta
	if _beat < BEAT:
		return
	_beat -= BEAT
	_count += 1
	var i := clampi(step_of(_world.player.global_position), 0, 5)
	var at := _wheels[i][0].global_position as Vector3 if _wheels[i].size() else _steam.position
	if _world.player.global_position.distance_to(at) > NEAR:
		return
	if _on[0] and _count % 2 == 0:
		Sound.note("n_drum", 0, at, -14.0)
	if _on[1]:
		Sound.note("n_pluck", [0, 2, 3, 2, 4, 2, 3, 1][_count % 8], at, -20.0)
	if _on[2] and _count % 8 == 0:
		Sound.note("n_bell", [0, 3, 2, 4][_count / 8 % 4], at, -16.0)
