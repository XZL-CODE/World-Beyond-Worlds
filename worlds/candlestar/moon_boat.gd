extends Node3D
## A small boat like a moon lying on its back. Whoever sits down in it is taken up, slowly, once round the sky over the garden,
## and brought back. Getting out on the way is no harm here.

const LAP := 64.0                     ## seconds for the whole way

var _world: World
var _boat: Prop
var _seat: Node3D
var _spot: Spot
var _home: Transform3D
var _way: Curve3D
var _t := -1.0                        ## 0..1 on the way, -1 at rest
var _told := false                    ## it has been said how one gets out


func setup(world: World, at: Vector3, yaw: float) -> void:
	_world = world
	name = "MoonBoat"
	_home = Transform3D(Basis(Vector3.UP, yaw), at)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_boat = Prop.make("moon_boat", false)
	add_child(_boat)
	_seat = Node3D.new()
	add_child(_seat)
	transform = _home
	_seat.transform = Transform3D(Basis(), _boat.data.marks.seat.origin)
	_spot = Spot.new("candlestar.use.sit", 3.4, _sit)
	add_child(_spot)
	var ahead := -_home.basis.z
	var side := ahead.cross(Vector3.UP)
	_way = Warden.path([at, at + ahead * 26.0 + Vector3.UP * 4.0, at + ahead * 74.0 + side * 22.0 + Vector3.UP * 19.0, at + ahead * 96.0 + side * 78.0 + Vector3.UP * 38.0, at + ahead * 58.0 + side * 128.0 + Vector3.UP * 47.0,
		at - ahead * 8.0 + side * 118.0 + Vector3.UP * 39.0, at - ahead * 44.0 + side * 62.0 + Vector3.UP * 22.0, at - ahead * 34.0 + side * 10.0 + Vector3.UP * 7.0, at] as Array[Vector3], 0.5)


func _sit() -> void:
	_spot.enabled = false
	_world.player.ride(_seat)
	_world.player.cam.ride_distance = 8.0
	_world.player.figure.bowl = 1.4
	Sound.play("boat_creak", global_position, -6.0)
	Sound.note("n_chime", 4, global_position)
	_t = 0.0
	_told = false


func _process(delta: float) -> void:
	var clock := Sky3D.clock
	var rock := Basis(Vector3.BACK, 0.035 * sin(clock * 0.7)) * Basis(Vector3.RIGHT, 0.025 * sin(clock * 0.53))
	if _t < 0.0:
		transform = Transform3D(_home.basis * rock, _home.origin + Vector3.UP * 0.03 * sin(clock * 0.8))
		return
	_t = minf(1.0, _t + delta / LAP)
	var k := smoothstep(0.0, 1.0, _t) * 0.55 + _t * 0.45
	var long := _way.get_baked_length()
	var p := _way.sample_baked(k * long, true)
	var d := _way.sample_baked(minf(k * long + 5.0, long), true) - _way.sample_baked(maxf(k * long - 5.0, 0.0), true)
	d.y = 0.0
	var turned := Basis.looking_at(d).slerp(_home.basis, maxf(smoothstep(0.06, 0.0, _t), smoothstep(0.93, 1.0, _t)))
	transform = Transform3D(turned * rock, p + Vector3.UP * 0.25 * sin(clock * 0.5) * smoothstep(0.0, 0.1, _t) * smoothstep(1.0, 0.9, _t))
	var who := _world.player
	var sits := who != null and who.mode == Player.Mode.RIDE and who.seat == _seat
	if sits and _t > 0.03 and not _told:
		_told = true
		Ui.hint("candlestar.use.out")
	if sits and _told and (Keys.hit("use") or Keys.hit("jump")):
		_get_out(who)
	if _t >= 1.0:
		if sits:
			_get_out(who)
		_t = -1.0
		_spot.enabled = true


func _get_out(p: Player) -> void:
	p.cam.ride_distance = 10.0
	p.figure.bowl = 0.0
	p.ride(null)
	p.velocity = global_basis.x * 2.0 + Vector3.UP * 4.0
	Sound.play("jump", p.global_position, -8.0)
