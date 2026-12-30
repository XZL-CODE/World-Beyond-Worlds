extends Node3D
## One of the three figures of stars that have come undone. Its stars hang where they cover the painted ones, seen from the horn below.
## A star sleeps at the foot of the horn; touched, it flies up to its place, and from there one goes from star to star, a thread of light
## behind. Each figure asks for something of its own:
##   whale    two of its stars have fallen into the water: one dives for them, as it would
##   crane    the thread holds only for a while; let go, it comes loose as far as the last knot
##   dragon   a pearl runs ahead from star to star and waits to be chased

signal joined

const CATCH := 6.5                    ## metres at which a star is touched
const COURT := 24.0                   ## metres within which a star notices somebody who keeps missing it
const FALLEN: Array[int] = [4, 8]     ## of the whale
const HOLD := 16.0                    ## seconds the crane's thread waits for the next star
const KNOT := 4                       ## every fourth star of the crane is a knot
const PEARL := 24.0                   ## metres at which the pearl runs on
const THREAD := Color(1.0, 0.80, 0.48)
const FAR := {whale = 150.0, crane = 132.0, dragon = 122.0}
const TUNE := {whale = [0, 2, 4, 2, 5, 7, 6, 4, 7, 9, 8, 11], crane = [4, 5, 7, 5, 8, 11, 9, 7, 12, 9, 7, 11], dragon = [0, 3, 1, 4, 2, 5, 7, 5, 8, 6, 9, 7, 10, 12, 14]}
const MOVES := {                      ## how much each star goes along when the figure stirs
	whale = [1.0, 0.72, 0.95, 0.32, 0.05], crane = [0, 0, 0, 0.1, 0.4, 1.0, 0.5, 0.5, 1.0, 0.1],
	dragon = [0.3, 0.3, 0.3, 0.5, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.9, 0.5, 0.5]}

var kind := ""
var awake := false                    ## the first star has been touched
var done := false
var got := 0                          ## how many stars are joined
var most := 0

var _world: World
var _foot: Vector3
var _home := PackedVector3Array()     ## the places of the stars
var _now := PackedVector3Array()      ## where they are
var _stars: Array[Prop] = []
var _threads: Array[Beam] = []
var _live: Beam                       ## from the last star to the lantern in the hand
var _call: MeshInstance3D             ## the light round the star that comes next
var _pool: MeshInstance3D             ## a ring on the water over a star that lies there: from high up one star among so many mirrored ones
var _pearl := Vector3.ZERO
var _pearl_at := 0                    ## the star the pearl sits at
var _left := 0.0                      ## seconds the thread still holds
var _slips := 0                       ## how often it has come loose: each time it is more patient
var _missed := 0.0                    ## seconds somebody has been about the next star without touching it: it reaches out to them
var _flown := 0.0                     ## the first star's way up
var _was := Vector3.INF
var _open := false
var _busy := false                    ## a picture is moving the stars


## eye: from where the stars cover the painted ones. foot: where the first one sleeps.
func setup(world: World, which: String, eye: Vector3, foot: Vector3) -> void:
	_world = world
	kind = which
	_foot = foot
	name = "Stars_" + which
	for d in world.land.lines["sky_" + which]:
		_home.append(eye + d * FAR[which])
	most = _home.size()
	_now = _home.duplicate()
	done = Game.has("story", "sign_" + which) or Game.has("beacon", which)
	if done:
		got = most
		set_process(false)
		return
	awake = Game.has("star", which + "_up")
	for i in most:
		if Game.has("star", "%s_%d" % [which, i]):
			got = i + 1
	if kind == "whale":
		for i in FALLEN:
			if i >= got:
				_now[i] = Vector3(_home[i].x, 0.7, _home[i].z)
	_pearl_at = got
	_pearl = _home[mini(got, most - 1)]
	_left = HOLD
	for i in most:
		var s := Prop.make("star_node", false, false)
		for g in s.glows:
			g.queue_free()
		s.glows.clear()
		s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # they turn and fly in _process
		add_child(s)
		_stars.append(s)
		if i > 0:
			var b := Beam.new(THREAD, 0.34)
			add_child(b)
			_threads.append(b)
	_live = Beam.new(THREAD, 0.16)
	add_child(_live)
	_call = Fx.gleam(Color(1.0, 0.80, 0.46, 0.85), 5.0, 0.55)
	add_child(_call)
	_pool = Fx.gleam(Color(1.0, 0.80, 0.46, 1.0), 26.0, 0.4, true)
	add_child(_pool)
	visible = false
	if awake:
		_flown = 1.0
	else:
		_now[0] = _foot
	_draw()


## The silence at its foot is gone: the stars can be seen and touched.
func open() -> void:
	if not done and not _open:
		_open = true
		visible = true


## What comes next.
func mark() -> Vector3:
	if kind == "dragon" and awake and _flown >= 1.0:
		return _pearl
	return _now[mini(got, most - 1)]


## Is the next star one that lies in the water?
func sunk() -> bool:
	return got < most and kind == "whale" and got in FALLEN


## The pearl has come to rest at the last star.
func resting() -> bool:
	return kind == "dragon" and got >= most - 1


func _process(delta: float) -> void:
	var p := _world.player
	if not _open or done or _busy or p == null:
		return
	if kind == "crane" and awake and _flown >= 1.0 and got > 0:
		_loosen(delta)
	if awake and _flown < 1.0:
		_rise(delta)
	elif kind == "dragon" and awake:
		_run(delta)
	var me := p.global_position + Vector3.UP * 0.8
	var from := _was if _was.is_finite() and _was.distance_to(me) < 8.0 else me
	_was = me
	if not p.held and (_flown == 0.0 or _flown >= 1.0):
		var near := Geometry3D.get_closest_point_to_segment(mark(), from, me).distance_to(mark())
		if near < COURT:
			_missed += delta
		if near < (4.0 if not awake else CATCH + _slips + clampf(_missed - 2.5, 0.0, 6.0) if not (kind == "dragon" and got < most - 1) else 0.0):
			_touch()
	_draw()


func _touch() -> void:
	if not awake:
		awake = true
		_flown = 0.001
		Game.note("star", kind + "_up", _foot, 5)
		Sound.note("n_glass", TUNE[kind][0], _foot)
		Sound.play("leap", _foot)
		Fx.burst("stars", _foot, {size = 1.2})
		return
	_take()


## The next star is joined.
func _take() -> void:
	var i := got
	var at := _now[i]
	got += 1
	_missed = 0.0
	_left = _holds()
	_ring(i, at)
	if kind != "crane" or got % KNOT == 0 or got == most:
		Game.note("star", "%s_%d" % [kind, i], at, 5)
	if kind == "whale" and i in FALLEN:
		_lift(i)
	if got >= most:
		done = true
		_finish()


func _ring(i: int, at: Vector3) -> void:
	Sound.note("n_glass", TUNE[kind][i], at, 2.0)
	Sound.note("n_chime", TUNE[kind][i], Vector3.INF, -9.0)
	Fx.burst({whale = "stars", crane = "feathers", dragon = "sparks"}[kind], at, {size = 1.5, amount = 0.8})
	Fx.burst("light", at, {size = 2.2})
	if kind == "crane":
		Sound.play("gale", at, -12.0, 1.3)
	_world.player.cam.kick(0.5)


## A star comes up out of the water behind whoever touched it, and goes back to its place.
func _lift(i: int) -> void:
	var from := _now[i]
	Sound.play("splash", from, -4.0)
	Fx.burst("splash", Vector3(from.x, 0.1, from.z), {size = 1.6})
	var t := create_tween()
	t.tween_method(func(k: float) -> void: _now[i] = from.lerp(_home[i], k), 0.0, 1.0, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The first star on its way up, slow enough to follow.
func _rise(delta: float) -> void:
	var before := _flown
	_flown = minf(1.0, _flown + delta / 7.0)
	var k := smoothstep(0.0, 1.0, _flown)
	var side := (_home[0] - _foot).cross(Vector3.UP).normalized()
	_now[0] = _foot.lerp(_home[0], k) + side * sin(k * TAU) * 7.0 + Vector3.UP * sin(k * PI) * 9.0
	if int(before * 26.0) != int(_flown * 26.0):
		Fx.burst("stars", _now[0], {amount = 0.3})


## The crane's thread wears thin; then it is gone back to the last knot.
func _loosen(delta: float) -> void:
	if got % KNOT == 0:
		_left = _holds()
		return
	_left -= delta
	if _left > 0.0:
		return
	var back := got / KNOT * KNOT
	for i in range(back, got):
		Fx.burst("feathers", _now[i], {amount = 0.5})
	got = back
	_slips = mini(_slips + 1, 4)
	_left = _holds()
	Sound.note("n_pluck", 0)
	Sound.note("n_pluck", 2, Vector3.INF, -6.0)
	Ui.toast("candlestar.toast.loose" if _slips < 2 else "candlestar.toast.patient")


func _holds() -> float:
	return HOLD * (1.0 + 0.5 * _slips)


## The pearl sits at a star until somebody comes near, then it is at the next. What it has left behind is joined.
func _run(delta: float) -> void:
	var to := _home[_pearl_at]
	if _pearl.distance_to(to) > 0.3:
		_pearl = _pearl.move_toward(to, delta * 34.0)
		return
	if got < _pearl_at:
		_take()
	var last := _pearl_at >= most - 1
	if last:
		var t := Sky3D.clock
		_now[most - 1] = to + Vector3(sin(t * 1.1), cos(t * 1.7) * 0.5, cos(t * 1.1)) * 2.0
		_pearl = _pearl.lerp(_now[most - 1], 0.5)
	elif _world.player.global_position.distance_to(_pearl) < PEARL and not _world.player.held:
		_pearl_at += 1
		Sound.play("dash", _pearl, -6.0, 1.4)


func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(Sky3D.clock * 3.2)
	for i in most:
		var is_next := i == got and (_flown >= 1.0 or i == 0)
		var size := 2.7 if i < got else 2.2 + 0.8 * beat if is_next else 1.5
		if i == 0 and _flown < 0.2:
			size = lerpf(1.0, 2.2, _flown * 5.0)
		_stars[i].transform = Transform3D(Basis(Vector3.UP, Sky3D.clock * 0.3 + i).scaled(Vector3.ONE * size), _now[i])
		_stars[i].set_lit(1.0 if i < got or is_next else 0.22)
	for i in most - 1:
		_threads[i].strength = 1.0
		_threads[i].reach(_now[i], _now[i + 1] if i + 1 < got else _now[i])
	_call.position = mark()
	_call.visible = _open and not done
	_pool.visible = _call.visible and sunk()
	_pool.position = Vector3(_call.position.x, 0.25, _call.position.z)
	var hand := _world.player
	if hand and got > 0 and not done and hand.global_position.distance_to(_now[got - 1]) < 90.0:
		_live.strength = clampf(_left / HOLD * 1.3, 0.0, 1.0) * (0.75 + 0.25 * sin(Sky3D.clock * lerpf(26.0, 3.0, clampf(_left / HOLD, 0.0, 1.0)))) if kind == "crane" else 0.8
		if kind == "dragon":
			_live.reach(_now[got - 1], _pearl)
		else:
			_trail_behind(hand.figure.point("lantern"), _now[got - 1])
	else:
		_live.visible = false


## The thread from the hand back to the last star. Where that star lies behind the eye it fades out before it would cross the picture.
func _trail_behind(hand: Vector3, star: Vector3) -> void:
	var eye := get_viewport().get_camera_3d().global_position
	var beside := Geometry3D.get_closest_point_to_segment(eye, hand, star)
	if beside.distance_to(eye) > 7.0 or beside.distance_to(star) < 1.0:
		_live.reach(star, hand)
	else:
		_live.reach(hand, hand + hand.direction_to(star) * maxf(hand.distance_to(beside) * 0.55, 0.8), 0.002)


func _finish() -> void:
	_draw()
	Sound.play("ring_all", _now[most - 1])
	joined.emit()


## The figure moves once, as what it is: the whale its tail, the crane its wings, the dragon all of itself. Then it is painted sky again.
func stir(seconds := 5.0) -> void:
	_busy = true
	_live.visible = false
	_call.visible = false
	_pool.visible = false
	var mid := Vector3.ZERO
	for v in _home:
		mid += v / most
	var from := _now.duplicate()
	var how: Array = MOVES[kind]
	var t := 0.0
	var beat := false
	while t < 1.0 and is_inside_tree():
		await World.frame()
		t = minf(1.0, t + get_process_delta_time() / seconds)
		var env := smoothstep(0.10, 0.30, t) * smoothstep(0.98, 0.70, t)
		var fade := smoothstep(1.0, 0.86, t)
		for i in most:
			var w: float = how[i] if i < how.size() else 0.0
			var up := 0.0
			match kind:
				"whale": up = sin((t - 0.12) * TAU * 1.25) * 15.0
				"crane": up = sin((t - 0.10) * TAU * 1.6 - w * 0.5) * 13.0
				"dragon": up = sin(i * 0.85 - t * 13.0) * 6.5
			_now[i] = from[i].lerp(_home[i], smoothstep(0.0, 0.12, t)) + Vector3.UP * up * w * env
			_stars[i].transform = Transform3D(Basis(Vector3.UP, i).scaled(Vector3.ONE * maxf(0.01, 3.4 * fade)), _now[i])
		for i in most - 1:
			_threads[i].width = 0.55
			_threads[i].strength = 1.5 * fade
			_threads[i].reach(_now[i], _now[i + 1])
		if t > 0.34 and not beat:
			beat = true
			match kind:
				"whale": Sound.play("whale", mid, 4.0, 1.25)
				"crane": Sound.play("crane", mid, 4.0)
				"dragon": Sound.play("dragon", mid, 2.0, 1.2)
	visible = false
	set_process(false)
