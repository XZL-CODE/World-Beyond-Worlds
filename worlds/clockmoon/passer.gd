extends Passer
## Yangui, the inkstone tortoise of the painted world, on his way along the desk on which this globe stands. He is very old and never
## remembers it: he bumps into it, and in here the snow falls upward. Then he stretches his neck and has a look at what it was.

signal bumped

const STRIDE := 0.64                  ## how far one round of his four legs takes him; all of this in metres of his own world
const ON_GROUND := 0.78               ## so much of a round each foot stands. Three always do
const LIFTED := 0.12                  ## he walks a little higher than he lies
const LEG := Vector3(0.34, 0.33, 0.12)        ## shoulder to elbow, elbow to ankle, ankle to sole: tools/bake/tortoise_walking.py
const SOFT := 0.03                    ## so little before it is straight a leg begins to give
const NAPE := Vector3(0, 0.60, -0.46)         ## where the skull sits on the neck
const TIED := Vector3(0.46, 1.05, -0.74)      ## the rod of the lantern, on the rim of the stone, on the hand away from the globe
const WICK := Vector3(0, -0.25, 0)            ## the flame, seen from where the lantern hangs
const HEAD := 1.55                    ## his eyes are so far before the middle of him
const PACE := 26.0
const EYES := 300.0                   ## where on his way his eyes are when he stops: from most places before the lit scroll
const LOOKS := 14.0                   ## seconds

var may_bump := func() -> bool: return true
var looks := LOOKS                    ## for so long this time

var _mat := ShaderMaterial.new()
var _body := Node3D.new()
var _neck: Node3D
var _skull: Node3D
var _legs: Array[Array] = []          ## arm, shin, foot; left hind, left fore, right hind, right fore: in this order they step
var _hips: Array[Vector3] = []
var _rod: Node3D
var _lantern := Node3D.new()
var _rounds: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _side := 1.0                      ## on which hand he has the globe
var _stop := 0.0
var _stood := -1.0                    ## seconds since he stopped; below 0 he has not yet
var _soon := false                    ## he has begun to slow down
var _hit := 9.0                       ## seconds since he bumped into it
var _swing := Vector2.ZERO            ## the lantern: forward, sideways
var _swings := Vector2.ZERO
var _age := 0.0


func _init(w: World, desk: float, scroll: Vector3) -> void:
	super(w)
	size = 400.0
	level = desk
	near = 1250.0
	half = 3000.0
	lost = Vector2(2000, 2750)
	pace = PACE
	first = 12.0
	pause = Vector2(150, 300)
	told = 900.0
	air = 0.36
	_mat.shader = load("res://shaders/giant_night.gdshader")
	_mat.set_shader_parameter("u_scroll_at", scroll)
	_mat.set_shader_parameter("u_ground", desk)
	_mat.set_shader_parameter("u_reach", 0.55 * size)
	_mat.set_shader_parameter("u_wide", Vector2(0.80, 1.10) * size)


func build() -> void:
	giant.add_child(_body)
	var trunk := PropData.of("tortoise_walking")
	_part("tortoise_walking", _body)
	_part("tortoise_tail", _joint(trunk.marks.tail.origin, _body))
	_neck = _joint(trunk.marks.neck.origin, _body)
	_part("tortoise_walking_neck", _neck)
	_skull = _joint(Vector3.ZERO, _body)
	_part("tortoise_walking_skull", _skull, 0.6)
	for x: float in [-1.0, 1.0]:
		for z: float in [1.0, -1.0]:
			_hips.append(Vector3(0.50 * x, 0.55, 0.60 * z))
			var leg: Array[Node3D] = []
			for part: String in ["arm", "shin", "foot"]:
				leg.append(_part("tortoise_walking_" + part, giant))
			_legs.append(leg)
	_rod = _joint(TIED, _body)
	_part("tortoise_walking_rod", _rod)
	giant.add_child(_lantern)
	_part("paper_lantern_ink", _lantern, 1.7).scale = Vector3.ONE * 0.62
	lamp(WICK, _lantern, 480.0)


## The desk he walks on belongs to his light and his shadow.
func desk(m: Mesh, at_: Vector3) -> void:
	var i := shape(m, self)
	i.material_override = _mat
	i.position = at_
	i.set_instance_shader_parameter("i_rim", 0.0)
	i.set_instance_shader_parameter("i_air", 0.5)


func _joint(at_: Vector3, on: Node3D) -> Node3D:
	var j := Node3D.new()
	j.position = at_
	on.add_child(j)
	return j


func _part(prop: String, on: Node3D, lit := 0.0) -> MeshInstance3D:
	var i := shape(PropData.of(prop).levels[0], on, lit)
	i.material_override = _mat
	return i


## Only in the east the hills are low and the desk goes by; there he comes from the north, where more of him is to be seen, or now and then
## from the south. The first time he is on his way already.
func come(_look: float) -> void:
	var known := Game.has("story", "passer")
	come_by(PI * 0.5, -1.0 if known and randf() < 0.35 else 1.0, half if known else 2300.0)


func come_by(a: float, turn: float, before: float) -> void:
	_side = turn
	_stood = -1.0
	_soon = false
	_hit = 9.0
	looks = LOOKS
	pace = PACE
	_rod.position = TIED * Vector3(-turn, 1, 1)
	_rod.scale.x = turn
	super(a, turn, before)
	_stop = (Vector3(0, 0, EYES) - _mid).dot(_along) - HEAD * size
	pose(0.0)


## Sets him down so many metres before the place where he stops.
func come_near(turn: float, before: float) -> void:
	come_by(PI * 0.5, turn, 0.0)
	at = _stop - before
	pose(0.0)


## Over the hills only a part of his way is to be seen, and from every place another one: it counts when his head has come out from behind them.
func _in_sight() -> bool:
	var head := _skull.global_position
	var eye := world.player.cam.global_position
	var far := eye.distance_to(head)
	var d := 12.0
	while d < far:
		var p := eye.lerp(head, d / far)
		if world.land.y_at(p.x, p.z) > p.y:
			return false
		d *= 1.06
	return _looks_at(head)


func go_away() -> void:
	super()
	_mat.set_shader_parameter("u_flame", 0.0)


func pose(delta: float) -> void:
	_age += delta
	_hit += delta
	_go(delta)
	giant.transform = place()
	var round_ := fposmod((at - _stop) / (STRIDE * size) + 0.015, 1.0)       # where he stops all four feet stand
	var sway := Vector3.ZERO                                                 # up at the shoulders, sideways, round
	var feet: Array[Vector3] = []
	for k in 4:
		var r := fposmod(round_ - 0.25 * k, 1.0)
		var swing := maxf(r - ON_GROUND, 0.0) / (1.0 - ON_GROUND)
		var to := STRIDE * ON_GROUND * (r / ON_GROUND - 0.5 if swing == 0.0 else 0.5 - smoothstep(0.0, 1.0, swing))
		var up := sin(PI * swing)
		var hip := _hips[k]
		feet.append(Vector3(signf(hip.x) * 0.68, LEG.z + 0.13 * up, signf(hip.z) * 0.67 + to))
		sway += Vector3(-signf(hip.z), signf(hip.x), 0.0) * up * up
		if delta > 0.0 and k % 2 == 1 and _rounds[k] > 0.8 and r < 0.2:
			Sound.play("giant_step", giant.transform * (feet[k] * Vector3(1, 0, 1)))
		_rounds[k] = r
	var jolt := exp(-_hit * 0.9) * sin(_hit * 2.6)
	var breath := sin(_age * TAU / 9.0) * (0.010 + 0.012 * _looking())
	_body.transform = Transform3D(Basis.from_euler(Vector3(-0.018 * sway.x + 0.035 * jolt, 0.022 * sin(TAU * round_), 0.036 * sway.y + 0.05 * jolt * _side))
			* Basis.from_scale(Vector3(1.0, 1.0 + breath, 1.0)), Vector3(-0.012 * sway.y, LIFTED + 0.010 * sin(TAU * 2.0 * round_), 0.05 * jolt))
	for k in 4:
		_leg(k, feet[k])
	_head(round_, jolt)
	_light(delta, sway, jolt)


## He walks, slows down where the globe is, bumps into it if he may, has his look, and goes on.
func _go(delta: float) -> void:
	if delta <= 0.0:
		return
	if _stood < 0.0:
		var left := _stop - at
		if left < 0.0:
			if not _soon:
				return                    # set down beyond it
			at = _stop
			_stood = 0.0
			pace = 0.0
		elif left < 60.0:
			if not _soon:
				_soon = true
				if may_bump.call():
					_hit = 0.0
					Sound.play("giant_knock", giant.position + Vector3.UP * size * 0.4)
					bumped.emit()
			pace = maxf(PACE * sqrt(left / 60.0), 1.5)
	else:
		_stood += delta
		pace = PACE * smoothstep(looks + 0.5, looks + 6.0, _stood)


## 0 to 1: how much of him is with what stands there.
func _looking() -> float:
	return smoothstep(1.0, 5.5, _stood) * (1.0 - smoothstep(looks, looks + 5.0, _stood))


func _head(round_: float, jolt: float) -> void:
	var w := _looking()
	var from := _body.transform * (_neck.position + NAPE)
	var to := (giant.global_transform.affine_inverse() * world.player.global_position - from).normalized() if w > 0.0 and world.player else Vector3.FORWARD
	var turn := clampf(atan2(-to.x, -to.z), -0.88, 0.88) * w        # three quarters: with both eyes on one he would be any animal
	var nod := 0.035 * sin(TAU * 2.0 * round_ + 0.8)
	var small := smoothstep(0.9, 0.0, _hit) * smoothstep(0.0, 0.25, _hit) + 0.5 * jolt        # drawn in when it knocks
	_neck.basis = Basis.from_euler(Vector3(nod - 0.24 * w + 0.16 * small, turn * 0.42, 0)) * Basis.from_scale(Vector3.ONE * (1.0 + 0.16 * w - 0.10 * small))
	_skull.transform = Transform3D(Basis.from_euler(Vector3(clampf(asin(clampf(to.y, -1.0, 1.0)), -0.16, 0.4) * w - 0.04 - 0.6 * nod, turn, 0.10 * w * _side)), _neck.transform * NAPE)


## The lantern hangs from the end of its rod and swings after every step.
func _light(delta: float, sway: Vector3, jolt: float) -> void:
	var d := minf(delta, 0.1)
	_swings += (Vector2(0.05 * sway.x - 0.9 * jolt, 0.10 * sway.y + 0.5 * jolt) - _swing * 2.0 - _swings * 0.35) * d
	_swing += _swings * d
	_lantern.transform = Transform3D(Basis.from_euler(Vector3(_swing.x, 0, _swing.y)), _body.transform * (_rod.transform * PropData.of("tortoise_walking_rod").marks.end.origin))
	_mat.set_shader_parameter("u_flame_at", giant.transform * (_lantern.transform * WICK))
	_mat.set_shader_parameter("u_flame", 4.5 * (0.96 + 0.04 * sin(_age * 2.1) * sin(_age * 3.7)))
	_mat.set_shader_parameter("u_over", Vector4(giant.position.x, giant.position.z, _along.x, _along.z))


## Two bones from the shoulder to the ankle: the elbow points back, the knee forward.
func _leg(k: int, ankle: Vector3) -> void:
	var hip := _body.transform * _hips[k]
	var way := ankle - hip
	var far := way.length()
	var whole := LEG.x + LEG.y - 0.004
	if far > whole - SOFT:
		far = whole - SOFT * exp((whole - SOFT - far) / SOFT)        # never quite straight: a knee that comes out of that jumps
	way = way.normalized()
	var a := (LEG.x * LEG.x - LEG.y * LEG.y + far * far) / (2.0 * far)
	var out := Vector3(0, 0, -signf(_hips[k].z))
	out = (out - way * out.dot(way)).normalized()
	var knee := hip + way * a + out * sqrt(maxf(LEG.x * LEG.x - a * a, 0.0))
	_legs[k][0].transform = _bone(hip, knee)
	_legs[k][1].transform = _bone(knee, ankle)
	_legs[k][2].transform = Transform3D(Basis(Vector3.UP, -0.14 * signf(_hips[k].x)), ankle)


func _bone(from: Vector3, to: Vector3) -> Transform3D:
	var y := (from - to).normalized()
	var x := y.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)
