extends "res://worlds/mote/tasks/task.gd"
## Small lamps in a circle blink one after another. Kindle them in the same order.

const PACE := 0.75                    ## seconds between two blinks
const REST := 1.8                     ## seconds before they begin again

var order: Array[int] = []
var have := 0

var _lamps: Array[Node3D] = []
var _flames: Array[Flame] = []
var _props: Array[Prop] = []
var _spots: Array[Spot] = []
var _hint: Node3D
var _t := -1.0
var _shown := -1
var _wrong := 0


func lay() -> void:
	var n := clampi(3 + world.depth, 4, 7)
	var middle := world.place("open")
	var turn := world.rng.randf() * TAU
	for i in n:
		var a := turn + TAU * i / n
		var p := middle + Vector3(cos(a), 0, sin(a)) * 5.4
		p.y = world.land.y_at(p.x, p.z)
		_stand(p, world.toward(p, middle), i)
		order.append(i)
	for i in range(n - 1, 0, -1):
		var k := world.rng.randi_range(0, i)
		var was := order[i]
		order[i] = order[k]
		order[k] = was
	_hint = glow(Vector3.ZERO, WARM, 0.8, 4.0)
	_hint.visible = false


func _stand(at: Vector3, yaw: float, i: int) -> void:
	var p := world.put(world.mood.lamp, at, yaw, 1.0 if world.mood.lamp == "stone_lamp" else 1.7)
	var hearth := at + Vector3.UP * 0.5
	if p:
		p.set_lit(0.0)
		if p.has_mark("flame"):
			hearth = p.at("flame").origin
	var f := Flame.new(0.22)
	add_child(f)
	f.global_position = hearth
	f.light.omni_range = 7.0
	var s := Spot.new("ui.use.kindle", 1.9, _touch.bind(i))
	s.position = at
	add_child(s)
	_lamps.append(p if p else f)
	_props.append(p)
	_flames.append(f)
	_spots.append(s)


func goal() -> Dictionary:
	return {text = "mote.goal.lamps", at = world.place("open", 1.5), have = func() -> int: return have, most = order.size()}


## The lamp whose turn it is.
func right() -> Spot:
	return _spots[order[mini(have, order.size() - 1)]]


func _process(delta: float) -> void:
	if over or world.player == null or not world.near(world.place("open"), 34.0):
		return
	_t += delta
	if _t > order.size() * PACE + REST:
		_t = 0.0
		_shown = -1
	var i := floori(_t / PACE)
	if i > _shown and i < order.size():
		_shown = i
		_blink(order[i], i)


func _blink(lamp: int, turn: int) -> void:
	var at := _flames[lamp].global_position
	Sound.note("n_chime", turn * 2, at)
	if turn < have:
		return                             # this one burns already
	Fx.ring(at + Vector3.DOWN * 0.3, 1.5, Color(WARM, 0.8), 0.7)
	_flames[lamp].set_amount(0.9, 0.12)
	_light(lamp, 0.9)
	await get_tree().create_timer(PACE * 0.62, false).timeout
	if order.find(lamp) >= have:
		_flames[lamp].set_amount(0.0, 0.35)
		_light(lamp, 0.0)


func _light(lamp: int, k: float) -> void:
	if _props[lamp]:
		_props[lamp].set_lit(k)


func _touch(lamp: int) -> void:
	if over:
		return
	if order[have] == lamp:
		have += 1
		_flames[lamp].set_amount(1.0, 0.5)
		_light(lamp, 1.0)
		_spots[lamp].enabled = false
		Sound.note("n_bell", have * 2, _flames[lamp].global_position)
		Fx.burst("sparks", _flames[lamp].global_position)
		_hint.visible = false
		if _wrong > 1:
			_point()
		if have == order.size():
			finish()
		return
	# out of turn: the last one goes dark, and the rest are shown again
	_wrong += 1
	have = maxi(have - 1, 0)
	_t = -0.9
	_shown = -1
	Sound.play("ui_back", _flames[lamp].global_position)
	for i in _flames.size():
		if order.find(i) >= have:
			_flames[i].set_amount(0.0, 0.6)
			_light(i, 0.0)
			_spots[i].enabled = true
	if _wrong == 1:
		Ui.toast("mote.toast.lamps")
	else:
		_point()


## After two mistakes the next one is marked.
func _point() -> void:
	if have < order.size():
		_hint.visible = true
		_hint.global_position = _flames[order[have]].global_position + Vector3.UP * 0.5
