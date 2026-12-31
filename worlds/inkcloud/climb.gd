extends Node3D
## The way up the tallest peak, which has no stair: small clouds to rest on, and only one's own rising air between them.
## Under every cloud one has reached the wind that was called stays, and the clouds come to meet whoever is about to land beside them.

signal reached(cloud: int)

const SIZE := 1.9
const TOP := 0.06                     ## the height of its back over its origin
const STRAYS := 5.0                   ## metres a cloud leaves its place to catch somebody
const SEES := 8.5                     ## metres round its place in which it notices them
const HURRIES := 8.0                  ## metres a second on the way to them, and home again
const STROLLS := 1.3
const FALLEN := 7.0                   ## metres below the last cloud where a fall ends

var next := 0                         ## the first cloud that has not been stepped on
var wanted := 0                       ## the one above where the traveller stood last
var peak := Vector3.ZERO              ## where one gets off after the last

var _clouds: Array[Prop] = []
var _at: Array[Vector3] = []
var _sink: PackedFloat32Array = []
var _off: Array[Vector3] = []         ## how far each has gone to meet somebody
var _foot := Vector3.ZERO
var _winds := {}                      ## the clouds that have one under them
var _t := 0.0


## foot: the ground it begins on. at: the clouds, lowest first. been: how many have been reached.
func setup(foot: Vector3, at: Array[Vector3], been: int) -> void:
	_foot = foot
	_at = at
	next = been
	_sink.resize(at.size())
	_off.resize(at.size())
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
		if on(_clouds[i].position, p):
			return i
	return -1


## Whether p stands on the back of a cloud that is here.
static func on(cloud: Vector3, p: Vector3) -> bool:
	var d := p - cloud
	return absf(d.x) < 4.2 and absf(d.z) < 3.4 and d.y > -0.6 and d.y < 0.7


## Fallen past the last cloud, be it onto some ledge of the peak, and not sailing away on purpose: the place to be brought back to,
## INF otherwise.
func missed(p: Player) -> Vector3:
	if wanted == 0 or p.mode == Player.Mode.CLIMB or p.velocity.y > (0.1 if p.is_on_floor() else -1.0):
		return Vector3.INF
	var last := top_of(wanted - 1)
	var d := p.global_position - last
	return last + Vector3.UP * 0.3 if d.y < -FALLEN and Vector2(d.x, d.z).length() < 24.0 else Vector3.INF


## Where a cloud would like to be, seen from its place: under whoever comes down near it.
static func to_meet(place: Vector3, p: Player) -> Vector3:
	var d := p.global_position - place
	if p.held or p.is_on_floor() or p.velocity.y > 1.0 or d.y < 0.2 or d.y > 9.0 or Vector2(d.x, d.z).length() > SEES:
		return Vector3.ZERO
	d += p.velocity * 0.2
	return Vector3(d.x, 0, d.z).limit_length(STRAYS)


func _physics_process(delta: float) -> void:
	var p := World.current.player if World.current else null
	if p == null or p.global_position.distance_squared_to(_at[_at.size() / 2]) > 22500.0:
		return
	_t += delta
	var stood := under(p.global_position) if p.is_on_floor() else -1
	if stood >= 0:
		wanted = stood + 1
	elif p.is_on_floor() and p.global_position.y > _at[-1].y + 1.0:
		wanted = _at.size()
	elif p.is_on_floor() and p.global_position.y < _foot.y + 4.0:
		wanted = 0
	for i in _clouds.size():
		var to := to_meet(_at[i], p)
		var was := _off[i]
		_off[i] = was.move_toward(to, delta * (HURRIES if to != Vector3.ZERO else STROLLS))
		_clouds[i].position.x = _at[i].x + _off[i].x
		_clouds[i].position.z = _at[i].z + _off[i].z
		if i == stood:
			p.global_position += _off[i] - was       # home again with whoever it caught
		_sink[i] = lerpf(_sink[i], 1.0 if i == stood else 0.0, 1.0 - exp(-delta * 3.0))
		_clouds[i].position.y = _at[i].y - 0.42 * _sink[i] + 0.07 * sin(_t * 0.9 + i * 1.7)
	if stood >= next:
		for i in range(next, stood + 1):
			leave_wind(i)
		next = stood + 1
		Sound.note("n_bell", stood * 2 % 11, top_of(stood), -3.0)
		Fx.burst("mist", top_of(stood), {size = 2.0})
		reached.emit(stood)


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
