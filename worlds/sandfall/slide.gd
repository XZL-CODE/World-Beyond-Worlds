extends Node3D
## A carpet at the top of the great dune, for going down it: sit, lean left and right, and let the sand do the rest.

const PULL := 11.0                    ## m/s² on a wall; slopes give their share
const DRAG := 0.018
const FAST := 27.0

var world: World
var sliding := false

var _home: Vector3
var _yaw := 0.0
var _rug: Node3D
var _seat: Node3D
var _spot: Spot
var _puff := 0.0


func setup(w: World, at: Vector3, yaw: float) -> void:
	world = w
	_home = at
	_yaw = yaw
	_rug = Node3D.new()
	_rug.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_rug)
	if PropData.exists("carpet"):
		var c := Prop.make("carpet", false)
		_rug.add_child(c)
		var b := c.data.bounds.size
		if b.x > b.z:
			c.rotation.y = PI * 0.5
		c.scale = Vector3.ONE * clampf(2.1 / maxf(b.x, b.z), 0.4, 1.4)
	else:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.2, 0.05, 2.0)
		m.mesh = box
		m.material_override = Mats.of("cloth")
		m.set_instance_shader_parameter("i_tint", Color(0.42, 0.30, 0.42))
		_rug.add_child(m)
	_seat = Node3D.new()
	_seat.position = Vector3(0, 0.06, 0.1)
	_rug.add_child(_seat)
	_spot = Spot.new("sandfall.use.slide", 2.4, _ride)
	add_child(_spot)
	_lay_back()


func _lay_back() -> void:
	_put(_home, _yaw)
	_spot.global_position = _home


func _put(at: Vector3, yaw: float) -> void:
	var n := world.land.normal_at(at.x, at.z, 1.2)
	var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
	ahead = (ahead - n * ahead.dot(n)).normalized()
	_rug.global_transform = Transform3D(Basis.looking_at(ahead, n), Vector3(at.x, at.y + 0.07, at.z))


func _ride() -> void:
	var p := world.player
	sliding = true
	var at := _home
	var yaw := p.cam.yaw
	var v := 4.0
	var far := p.cam.ride_distance
	p.cam.ride_distance = 6.2
	_put(at, yaw)
	p.ride(_seat)
	Sound.play("jump_1", at)
	Ui.step("slide", "move", "sandfall.step.slide")
	var t := 0.0
	var drop := 0.0
	var was := at.y
	while is_inside_tree() and p.mode == Player.Mode.RIDE:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if get_tree().paused:
			continue
		var dt := get_process_delta_time()
		t += dt
		var m := Keys.move()
		yaw -= m.x * dt * 1.5
		var ahead := Vector3(-sin(yaw), 0, -cos(yaw))
		var n := world.land.normal_at(at.x, at.z, 1.5)
		# the slope draws the carpet round to its own way down
		var down := Vector3(n.x, 0, n.z)
		if down.length() > 0.05:
			yaw = lerp_angle(yaw, atan2(-down.x, -down.z), minf(1.0, dt * 0.5))
		v = clampf(v + (down.dot(ahead) * PULL - DRAG * v * v - 0.9 - 5.0 * maxf(m.y * -1.0, 0.0)) * dt, 0.0, FAST)
		at += ahead * v * dt
		var ground := world.land.y_at(at.x, at.z)
		# over an edge it flies a little
		drop -= 16.0 * dt
		at.y += drop * dt
		var flies := at.y > ground + 0.02
		if not flies:
			at.y = ground
			drop = clampf((ground - was) / maxf(dt, 0.001), -20.0, 6.0)
		was = ground
		_put(at, yaw)
		p.cam.yaw = lerp_angle(p.cam.yaw, yaw, minf(1.0, dt * 2.2))
		Sound.loop("sandfall", clampf(v / FAST, 0.0, 0.8), self)
		_puff -= dt * v
		if _puff < 0.0 and not flies:
			_puff = 2.6
			Fx.burst("sand", at - ahead * 0.8, {size = 1.2, speed = 0.6 + v * 0.05, dir = Vector3.UP - ahead * 0.5})
		if t > 1.0 and (Keys.hit("jump") or Keys.hit("use")) or t > 2.5 and v < 1.2:
			break
	Sound.loop("sandfall", 0.0, self)
	Ui.step_done("slide")
	p.cam.ride_distance = far
	p.ride(null)
	p.push(Vector3.UP * 2.5)
	Game.note("story", "sandfall.slid", at, 15)
	sliding = false
	await get_tree().create_timer(2.5, false).timeout
	if is_inside_tree():
		Fx.burst("sand", _rug.global_position, {size = 1.2})
		_lay_back()


func _exit_tree() -> void:
	Sound.loop("sandfall", 0.0, self)
