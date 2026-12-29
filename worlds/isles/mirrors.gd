extends Node3D
## The observatory's riddle: a sunstone throws a beam, and three bronze mirrors pass it on to the brazier if they are turned right.
## The beam is always drawn as far as it gets, so every turn shows at once whether it helped.

signal solved

const STEP := PI / 8.0
const LONG := 30.0                    ## metres a beam goes when nothing stops it
const CATCH := 0.85                   ## metres from the middle of a mirror that still count as hitting it
const HEIGHT := 1.4
const TURNED: Array[int] = [-2, -3, -2]    ## steps each mirror is away from right at the beginning

var done := false

var _mirrors: Array[Prop] = []
var _spots: Array[Spot] = []
var _right: PackedFloat32Array = []   ## the turn each should have
var _yaw: PackedFloat32Array = []     ## where each stands now
var _aim: PackedFloat32Array = []     ## where each is turning to
var _at: Array[Vector3] = []          ## the sunstone, the mirrors, the brazier
var _beams: Array[Beam] = []
var _reached := 0


## terrace: the prop with the marks sun, mirror_a..c and brazier.
func setup(terrace: Prop, already: bool) -> void:
	done = already
	_at.append(terrace.at("sun").origin)
	for m: String in ["mirror_a", "mirror_b", "mirror_c"]:
		_at.append(terrace.at(m).origin)
	_at.append(terrace.at("brazier").origin)
	for i in 3:
		var here := _at[i + 1]
		var from := (here - _at[i])
		var to := (_at[i + 2] - here)
		from.y = 0.0
		to.y = 0.0
		var face := to.normalized() - from.normalized()
		var right := atan2(-face.x, -face.z)
		_right.append(right)
		_yaw.append(right if done else right + TURNED[i] * STEP)
		_aim.append(_yaw[i])
		var p := Prop.make("mirror")
		p.position = here
		p.rotation.y = _yaw[i]
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # turned by a tween, together with its light
		add_child(p)
		_mirrors.append(p)
		var s := Spot.new("ui.use.turn", 2.3, _turn.bind(i))
		s.position = here
		s.enabled = not done
		add_child(s)
		_spots.append(s)
	for i in 4:
		var b := Beam.new(Color(1.0, 0.80, 0.50), 0.16)
		add_child(b)
		_beams.append(b)
	_trace()
	_settle()


## Turns still to make until this mirror stands right.
func off(i: int) -> int:
	return posmod(roundi((_right[i] - _aim[i]) / STEP), roundi(TAU / STEP))


func _turn(i: int) -> void:
	var who := World.current.player
	who.figure.play("pick")
	Sound.play("stone_turn", _at[i + 1])
	_aim[i] += STEP
	var was := _reached                # before the light moves with the mirror
	var t := create_tween()
	t.tween_method(func(y: float) -> void:
		_yaw[i] = y
		_mirrors[i].rotation.y = y
		_trace(), _yaw[i], _aim[i], 0.55).set_trans(Tween.TRANS_SINE)
	await t.finished
	_trace()
	_settle()
	if _reached > was:
		Sound.note("n_glass", _reached * 2, _at[mini(_reached + 1, 4)])


## A mirror that passes the light on to the next one stays as it is: one turn too many would mean going all the way round again.
func _settle() -> void:
	for i in mini(_reached, 3):
		if off(i) != 0:
			return
		_spots[i].enabled = false


## Follows the light from the sunstone, mirror by mirror.
func _trace() -> void:
	var from := _at[0]
	var way := _flat(_at[1] - _at[0])
	var on := 1                        # the thing the beam meets next
	var last := -1
	_reached = 0
	for k in _beams.size():
		if on < 0:
			_beams[k].visible = false
			continue
		var end := _at[on]
		end.y = from.y if on == 4 else _at[on].y + HEIGHT
		_beams[k].reach(from, end)
		if on == 4:
			_reached = 4
			on = -1
			_solve()
			continue
		_reached = maxi(_reached, k)
		var n := Vector3(-sin(_yaw[on - 1]), 0, -cos(_yaw[on - 1]))
		if way.dot(n) > -0.08:
			on = -1                    # it meets the back of the mirror
			continue
		way = way - n * 2.0 * way.dot(n)
		last = on
		from = end
		on = _meets(from, way, last)
		if on < 0 and k + 1 < _beams.size():
			_beams[k + 1].reach(from, from + way * LONG, 1.0)
			for j in range(k + 2, _beams.size()):
				_beams[j].visible = false
			return


## The first mirror, or the brazier, that a ray from here runs into; -1 for none.
func _meets(from: Vector3, way: Vector3, but: int) -> int:
	var best := -1
	var near := LONG
	for i in range(1, 5):
		if i == but:
			continue
		var d := _at[i] - from
		d.y = 0.0
		var along := d.dot(way)
		if along < 0.5 or along > near:
			continue
		if (d - way * along).length() < CATCH:
			near = along
			best = i
	return best


func _solve() -> void:
	if done:
		return
	done = true
	for s in _spots:
		s.enabled = false
	solved.emit()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized()
