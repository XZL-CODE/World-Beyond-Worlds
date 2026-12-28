extends Node3D
## The way up the tallest peak, which has no stair: small clouds to rest on, and only one's own rising air between them.
## Under every cloud one has reached the wind that was called stays, so a fall costs little.

signal reached(cloud: int)

const SIZE := 1.9
const TOP := 0.06                     ## the height of its back over its origin

var next := 0                         ## the first cloud that has not been stepped on
var peak := Vector3.ZERO              ## where one gets off after the last

var _clouds: Array[Prop] = []
var _at: Array[Vector3] = []
var _sink: PackedFloat32Array = []
var _foot := Vector3.ZERO
var _winds := {}                      ## the clouds that have one under them
var _t := 0.0


## foot: the ground it begins on. at: the clouds, lowest first. been: how many have been reached.
func setup(foot: Vector3, at: Array[Vector3], been: int) -> void:
	_foot = foot
	_at = at
	next = been
	_sink.resize(at.size())
	for i in at.size():
		var c := Prop.make("small_cloud")
		c.position = at[i]
		c.rotation.y = i * 2.1
		c.scale = Vector3.ONE * SIZE
		add_child(c)
		_clouds.append(c)
	for i in been:
		leave_wind(i)


## Where one stands to call the wind for this cloud; the one after the last is the peak.
func below(i: int) -> Vector3:
	return _foot if i == 0 else top_of(i - 1)


## The lowest cloud whose back is higher than y; as many as there are when none is.
func above(y: float) -> int:
	var i := 0
	while i < _at.size() and top_of(i).y < y + 0.7:
		i += 1
	return i


func top_of(i: int) -> Vector3:
	return _at[i] + Vector3.UP * TOP * SIZE


## The cloud that is stood on, or -1.
func under(p: Vector3) -> int:
	for i in _at.size():
		var d := p - _clouds[i].position
		if absf(d.x) < 4.2 and absf(d.z) < 3.4 and d.y > -0.6 and d.y < 0.7:
			return i
	return -1


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null or p.global_position.distance_squared_to(_at[_at.size() / 2]) > 22500.0:
		return
	_t += delta
	var on := under(p.global_position) if p.is_on_floor() else -1
	for i in _clouds.size():
		_sink[i] = lerpf(_sink[i], 1.0 if i == on else 0.0, 1.0 - exp(-delta * 3.0))
		_clouds[i].position.y = _at[i].y - 0.42 * _sink[i] + 0.07 * sin(_t * 0.9 + i * 1.7)
	if on >= next:
		for i in range(next, on + 1):
			leave_wind(i)
		next = on + 1
		Sound.note("n_bell", on * 2 % 11, top_of(on), -3.0)
		Fx.burst("mist", top_of(on), {size = 2.0})
		reached.emit(on)


## The wind stays under this cloud.
func leave_wind(i: int) -> void:
	if _winds.has(i):
		return
	_winds[i] = true
	var from := below(i)
	var to := top_of(i) if i < _at.size() else peak
	# beside the cloud above, so that one comes up past its edge and not against its belly
	var out := Vector3(from.x - to.x, 0, from.z - to.z).normalized()
	var at := from + (to - from) * Vector3(0.30, 0, 0.30) + out * 0.2
	at.y = from.y - 0.3
	World.current.updraft(at, 2.4, to.y - from.y + 6.5, 10.5)
