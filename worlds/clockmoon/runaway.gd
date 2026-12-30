extends Node3D
## A paper rabbit with a candle in it that has got away. It bounds along its way from rest to rest, looks back, and only goes on when
## somebody comes near; on its last stretch from the street below it as well. At the end of each of the three stretches it is out of breath and lets itself be touched.
## Whoever cannot follow it over the roofs is not left behind: after a while it comes down to them.

signal caught(times: int)
signal rested(leg: int, at: int)
signal home

const PACE := 8.6
const SHY := 7.0                     ## metres at which it goes on
const TOUCH := 2.4
const HOP := 1.9                     ## metres of one bound
const PATIENCE := 75.0                ## seconds of a stretch after which it comes down to whoever stands below, or behind the houses
const DOWN: Array[int] = [2, 1, 3]    ## per stretch: the rest it comes to then

var times := 0                       ## how often it has been touched
var running := false                 ## let go
var tired := false                   ## it has come down by itself
var way: Array[PackedVector3Array] = []   ## per stretch: every bend of its way, the rests among them
var rests: Array[Array] = []         ## per stretch: which bends are rests

var _prop: Prop
var _gleam: MeshInstance3D
var _at := 0                         ## the rest it sits on, in rests[times]
var _busy := false
var _sat := 0.0
var _time := 0.0
var _long := 0.0                      ## seconds since this stretch began


func setup(already: int, stand: Vector3) -> void:
	times = already
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it is moved in _process
	_prop = Prop.make("rabbit_lantern", false) if PropData.exists("rabbit_lantern") else Prop.stand_in("rabbit_lantern")
	add_child(_prop)
	_gleam = Fx.gleam(Color(1.0, 0.70, 0.36, 0.8), 2.4, 0.6)
	_gleam.position.y = 0.45
	add_child(_gleam)
	_prop.set_lit(1.0)
	position = stand


## Off it goes, or on from where it was.
func start() -> void:
	running = true
	_at = 0
	_long = 0.0
	await _go_to(way[times], 0, rests[times][0])


## It sits at the end of a stretch and lets itself be touched.
func out_of_breath() -> bool:
	return running and not _busy and times < 3 and (tired or _at == rests[times].size() - 1)


func _process(delta: float) -> void:
	_time += delta
	_long += delta
	if not running or times >= 3:
		return
	var p := World.current.player
	if p == null:
		return
	if _busy:
		return
	_sat += delta
	var to := p.global_position - global_position
	# it sits, looks back, and trembles when it is out of breath
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 4.0))
	var spent := out_of_breath()
	_prop.position.y = absf(sin(_time * (9.0 if spent else 3.0))) * (0.05 if spent else 0.10)
	_prop.rotation.z = 0.05 * sin(_time * 13.0) if spent else 0.0
	if spent:
		if to.length() < TOUCH and _sat > 0.3:
			_touched()
	elif _long > PATIENCE and _sat > 3.0 and p.is_on_floor() and (to.y < -3.0 or times == 2 and p.global_position.y < World.current.land.y_at(p.global_position.x, p.global_position.z) + 1.0):
		tired = true
		var from: int = rests[times][_at]
		_at = DOWN[times]
		_go_to(way[times], from, rests[times][_at])
	elif Vector3(to.x, to.y * (0.6 if times < 2 else 0.35), to.z).length() < SHY and _sat > 0.25:
		_at += 1
		_go_to(way[times], rests[times][_at - 1], rests[times][_at])


func _touched() -> void:
	times += 1
	_busy = true
	tired = false
	Sound.note("n_glimmer", 4 + times, global_position)
	Sound.note("n_bell", 4 + times, global_position, -4.0)
	Fx.burst("sparks", global_position + Vector3.UP * 0.5)
	Fx.ring(global_position, 2.5)
	var t := create_tween()
	t.tween_property(_prop, "rotation:y", TAU, 0.7).from(0.0).set_trans(Tween.TRANS_BACK)
	caught.emit(times)
	await get_tree().create_timer(1.1, false).timeout
	if not is_inside_tree():
		return
	_busy = false
	if times < 3:
		_at = 0
		_long = 0.0
		await _go_to(way[times], 0, rests[times][0])


## Bounds along the bends from one to the other, there or back.
func _go_to(line: PackedVector3Array, from: int, to: int) -> void:
	_busy = true
	var leg := times
	if global_position.distance_to(line[from]) > 0.5:
		await _step(line[from])
	var on := 1 if to > from else -1
	for i in range(from + on, to + on, on):
		if not is_inside_tree():
			return
		await _step(line[i])
	_busy = false
	_sat = 0.0
	rested.emit(leg, _at)


## One straight piece: small bounds on the level, one long arc over a gap or down from a roof.
func _step(to: Vector3) -> void:
	var a := global_position
	var flat := Vector2(to.x - a.x, to.z - a.z).length()
	var fly := flat > 16.0
	var seconds := maxf(a.distance_to(to) / (PACE * (1.15 if fly else 1.0)), 0.12)
	var hops := maxi(1, roundi(flat / HOP)) if not fly else 1
	var high := 0.55 if not fly else 4.0
	var t := 0.0
	var heard := -1
	while t < 1.0 and is_inside_tree():
		await World.frame()
		if not is_inside_tree():
			return
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / seconds)
		global_position = a.lerp(to, t) + Vector3.UP * absf(sin(t * hops * PI)) * high
		if flat > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(a.x - to.x, a.z - to.z), 1.0 - exp(-dt * 21.0))
		_prop.rotation.x = 0.35 * cos(t * hops * PI * 2.0) if not fly else 0.2 * sin(_time * 5.0)
		if int(t * hops) != heard and not fly:
			heard = int(t * hops)
			Fx.burst("snow", global_position, {amount = 0.25, size = 0.6})
			Sound.play("bounce", global_position, -16.0, 1.7)
	_prop.rotation.x = 0.0


## Into the brazier: the last bound.
func go_home(at: Vector3) -> void:
	running = false
	await _step(at)
	if is_inside_tree():
		Fx.burst("sparks", at)
		visible = false
		home.emit()
