class_name Wisp
extends Node3D
## The light that shows the way (Q). Leaves the lantern, goes ahead along the way to the goal, and waits for those who are slow.

const LIVES := 16.0
const LEAD := 8.0                     ## metres it keeps ahead
const PACE := 11.0
const COLOR := Color(1.0, 0.80, 0.46)

static var _one: Wisp

var world: World
var _path := PackedVector3Array()
var _long := PackedFloat32Array()     ## how far along the way each point is
var _to := Vector3.ZERO
var _at := 0.0
var _t := 0.0
var _drop := 0.0
var _here := 0                        ## the point of the way the traveller has reached
var _look: MeshInstance3D
var _light: OmniLight3D
var _pos := Vector3.ZERO


## Sends one off. Returns false when there is nowhere to go.
static func send(w: World, to: Vector3) -> bool:
	if not to.is_finite() or w.player == null:
		return false
	if is_instance_valid(_one):
		_one.queue_free()
	_one = Wisp.new()
	_one.world = w
	_one._to = to
	w.add_child(_one)
	return true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var p := world.player
	_pos = p.figure.point("lantern") if p.figure else p.global_position + Vector3.UP
	_path = _find_way(p) if world.way else PackedVector3Array()
	if _path.size() < 2:
		_path = PackedVector3Array([p.global_position, _to])
	_long.append(0.0)
	for i in range(1, _path.size()):
		_long.append(_long[i - 1] + _path[i].distance_to(_path[i - 1]))
	_look = Fx.gleam(COLOR, 0.55, 0.9)
	add_child(_look)
	_light = OmniLight3D.new()
	_light.light_color = COLOR
	_light.omni_range = 5.0
	_light.light_energy = 1.1
	add_child(_light)
	Sound.note("n_glimmer", 4, _pos)
	_process(0.0)


## On foot, or over the water for someone in a boat, as long as that comes near the goal.
func _find_way(p: Player) -> PackedVector3Array:
	if p.seat and p.seat.get_parent() is Boat:
		var lift := world.way.lift_to(_to) if _to.y - world.way.floor_at(_to.x, _to.z) > Way.HIGH else []
		var shore: Vector3 = lift[0] if lift.size() else _to
		var sea := world.way.sail(p.global_position, shore)
		if sea.size() and sea[sea.size() - 1].distance_to(shore) < 60.0:
			return sea
	if Room.within and Room.within.doors.size():
		var out := Room.within.way_out(p.global_position)
		return out + world.way.find(out[-1], _to)
	return world.way.find(p.global_position, _to)


func _process(delta: float) -> void:
	_t += delta
	var p := world.player
	if p == null or _t > LIVES:
		_leave()
		return
	# where the traveller is along the way
	var feet := p.global_position
	while _here + 1 < _path.size() and feet.distance_squared_to(_path[_here + 1]) < feet.distance_squared_to(_path[_here]) + 0.01:
		_here += 1
	var whole := _long[_long.size() - 1]
	var want := minf(_long[_here] + LEAD + minf(_t * 1.5, 5.0), whole)
	_at = move_toward(_at, want, maxf(PACE, p.velocity.length() * 1.3) * delta)
	var aim := _point(_at)
	var left := feet.distance_to(_to)
	if _at >= whole - 0.5:
		# there: goes up to the goal itself and circles it
		aim = _to if left < 60.0 else aim
		aim += Vector3(cos(_t * 2.4), 0.3 * sin(_t * 1.7), sin(_t * 2.4)) * 0.8
	aim += Vector3(sin(_t * 2.1) * 0.35, 1.25 + sin(_t * 3.3) * 0.22, cos(_t * 1.7) * 0.35)
	_pos = _pos.lerp(aim, 1.0 - exp(-delta * 5.0))
	global_position = _pos
	_drop -= delta
	if _drop < 0.0:
		_drop = 0.16
		Fx.burst("light", _pos, {amount = 0.18, size = 0.5, speed = 0.25})
	if left < 3.5:
		_leave()


func _point(d: float) -> Vector3:
	var i := clampi(_long.bsearch(d), 1, _path.size() - 1)
	var a := _long[i - 1]
	return _path[i - 1].lerp(_path[i], clampf((d - a) / maxf(_long[i] - a, 0.001), 0.0, 1.0))


func _leave() -> void:
	set_process(false)
	Fx.burst("light", global_position, {amount = 0.6, size = 0.7})
	queue_free()
