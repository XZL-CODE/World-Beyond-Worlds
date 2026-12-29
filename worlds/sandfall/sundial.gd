extends Node3D
## The court of the great sundial. Whoever turns the bronze ring turns the sun, and with it all the light of the desert.
## The shadow of the needle runs over twelve signs; three of them, one after another, want it to rest on them.

signal lit(k: int)                    ## the k-th sign has had its shadow
signal solved

const ASKED: Array[int] = [1, 4, 8]   ## the signs the plinth names, counted from 0: wave, bell, moon
const HEIGHT := 56.0                  ## of the sun while the ring is in hand: the shadow of the needle's globe then falls round a sign
const REACH := 7.0                    ## metres from the needle to a sign, when the floor has no marks
const FASTEST := 0.75                 ## radians a second
const HIT := 0.085                    ## radians beside the middle of a sign that still count
const REST := 0.55                    ## seconds the shadow has to stay

var world: World
var done := false
var turning := false
var found := 0                        ## how many of the three are lit
var read := false                     ## the plinth has been read

var _mid: Vector3
var _ring: Prop
var _signs: Array[MeshInstance3D] = []
var _where: PackedFloat32Array = []   ## the azimuth of each sign from the needle
var _spot: Spot
var _round := 2.6                     ## metres from the needle to whoever walks the ring round
var _hold: Node3D
var _light: Dictionary
var _az := 0.0                        ## of the sun, radians
var _turned := 0.0                    ## of the ring
var _v := 0.0
var _rests := 0.0
var _over := -1
var _eye: Transform3D
var _last := 0.0


## floor: the court, with marks gnomon, sign_1 … sign_12, plinth, beacon.
func setup(w: World, floor_: Prop, yaw: float, already: int, solved_before: bool) -> void:
	world = w
	found = already
	done = solved_before
	_mid = floor_.at("plinth").origin
	w.put("sundial_gnomon", floor_.at("gnomon").origin, yaw)
	_ring = w.put("sundial_ring", _mid, yaw, 1.0, false)
	_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # turned in _process, like the hands on it
	if PropData.exists("sundial_ring"):
		_round = clampf(_ring.data.bounds.size.x * 0.5 + 0.12, 1.6, 6.0)
	# seen from the side away from the great dune, so that the thread stands behind the needle
	var back := Vector3(_mid.x, 0, _mid.z).normalized()
	_eye = w.view(_mid + back * 18.0 + Vector3(-back.z, 0, back.x) * 6.0 + Vector3.UP * 14.0, _mid - back * 6.0)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.9, 3.3)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/sandfall_story_sign.gdshader")
	for i in 12:
		var a := PI - TAU * i / 12.0 + yaw
		var p := _mid + Vector3(sin(a), 0, cos(a)) * REACH
		if floor_.has_mark("sign_%d" % (i + 1)):
			p = floor_.at("sign_%d" % (i + 1)).origin
		a = atan2(p.x - _mid.x, p.z - _mid.z)
		var s := MeshInstance3D.new()
		s.mesh = mesh
		s.material_override = paint
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = p + Vector3.UP * 0.03
		s.rotation.y = a
		add_child(s)
		_signs.append(s)
		_where.append(a)
	for k in found if not done else 3:
		_signs[at(k)].set_instance_shader_parameter("i_on", 1.0)
	_light = Hours.blend(w.hour("noon"), w.hour("gold"), 0.42)
	_hold = Node3D.new()
	_hold.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_hold)
	_spot = Spot.new("sandfall.use.ring", _round + 1.7, _grip)
	_spot.position = Vector3(_mid.x, floor_.at("read").origin.y, _mid.z)
	_spot.enabled = not done
	add_child(_spot)
	_az = _where[at(0)] + PI + 0.62
	_last = _az


## Which of the twelve is the k-th that is asked for.
func at(k: int) -> int:
	return ASKED[clampi(k, 0, 2)]


## Where that sign lies.
func place_of(k: int) -> Vector3:
	return _signs[at(k)].global_position


func middle() -> Vector3:
	return _mid


## How far the ring still has to go for the sign that is asked for now: radians, the short way round.
func off() -> float:
	return wrapf(_where[at(found)] + PI - _az, -PI, PI)


func _look(az: float) -> Dictionary:
	var h := _light.duplicate()
	h.sun = Vector2(rad_to_deg(az), HEIGHT)
	return h


## Both hands on the ring: left and right walk it round, until E or a jump lets it go or the three are lit.
func _grip() -> void:
	var p := world.player
	turning = true
	_v = 0.0
	_rests = 0.0
	var way := p.global_position - _mid
	_turned = atan2(way.x, way.z)
	_put_hands(0.0, get_process_delta_time())
	p.ride(_hold)
	p.figure.state = "walk"
	p.cam.shot(p.cam.global_transform, _eye, 1.9, 50.0)
	Sound.play("lever", _mid)
	if found == 0 and not Game.has("story", "sandfall.sign_1"):
		_az = _where[at(0)] + PI + 0.62
	world.sky.sweep(_look(_az), 2.2)
	Ui.step("ring", "move", "sandfall.step.ring")
	await _wait(2.3)
	while turning and is_inside_tree():
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if get_tree().paused:
			continue
		var dt := get_process_delta_time()
		_turn(dt)
		if Keys.hit("use") or Keys.hit("jump"):
			break
	if not is_inside_tree():
		return
	Ui.step_done("ring")
	Sound.loop("gears", 0.0, self)
	turning = false
	if found >= 3:
		await _open(p)
	else:
		_let_go(p)
		p.cam.release(1.4)
		world.sky.sweep(world.hour(world.stage()), 5.0)


func _let_go(p: Player) -> void:
	p.ride(null)
	var out := _hold.global_position - _mid
	out.y = 0.0
	var feet := _mid + out.normalized() * (_round + 0.5)
	feet.y = _spot.global_position.y + 0.1
	p.warp(feet, World.toward(feet, _mid), false)


func _put_hands(v: float, dt: float) -> void:
	var a := _turned
	var here := _mid + Vector3(sin(a), 0, cos(a)) * _round
	here.y = _spot.global_position.y + 0.02
	_hold.global_position = here
	# he leans into it, along the ring; at rest he faces the middle
	var along := a - PI * 0.5 if v > 0.0 else a + PI * 0.5
	_hold.rotation.y = lerp_angle(_hold.rotation.y, along if absf(v) > 0.05 else a, 1.0 - exp(-dt * 9.0))


func _turn(dt: float) -> void:
	var p := world.player
	var m := Keys.move().x
	var to := off()
	if absf(m) < 0.1 and absf(to) < 0.14 and absf(_v) < 0.3:
		_v = to * 3.0                     # a notch that draws the shadow in
	else:
		_v = move_toward(_v, m * FASTEST, dt * (1.5 if absf(m) > 0.1 else 2.6))
	_az = wrapf(_az + _v * dt, -PI, PI)
	_turned += _v * dt
	_ring.rotation.y += _v * dt
	_put_hands(_v, dt)
	p.figure.state = "walk"
	p.figure.speed = absf(_v) * _round
	Sound.loop("gears", clampf(absf(_v) * 0.8, 0.0, 0.7), self)
	if absf(wrapf(_az - _last, -PI, PI)) > 0.004:
		_last = _az
		world.sky.now = _look(_az)
		world.sky.apply()
	_under_shadow(dt)


## What the shadow lies on. A sign answers as it comes and goes; the right one keeps it.
func _under_shadow(dt: float) -> void:
	var now := -1
	for i in 12:
		if absf(wrapf(_az + PI - _where[i], -PI, PI)) < HIT:
			now = i
	if now != _over:
		if _over >= 0 and not _is_lit(_over):
			_signs[_over].set_instance_shader_parameter("i_on", 0.0)
		_over = now
		_rests = 0.0
		if now >= 0 and not _is_lit(now):
			Sound.note("n_pluck", now, _signs[now].global_position, -4.0)
			_signs[now].set_instance_shader_parameter("i_on", 0.28)
	if now < 0 or now != at(found) or found >= 3:
		return
	_rests += dt
	_signs[now].set_instance_shader_parameter("i_on", 0.28 + 0.5 * _rests / REST)
	if _rests > REST:
		_signs[now].set_instance_shader_parameter("i_on", 1.0)
		Sound.note("n_bell", 2 + found * 2, _signs[now].global_position)
		Fx.ring(_signs[now].global_position + Vector3.UP * 0.1, 3.0, Color(1.0, 0.74, 0.40), 1.0)
		Fx.burst("light", _signs[now].global_position + Vector3.UP * 0.3, {size = 1.2})
		found += 1
		_rests = 0.0
		Game.note("story", "sandfall.sign_%d" % found, _signs[now].global_position, 10)
		lit.emit(found)
		if found >= 3:
			turning = false


func _is_lit(i: int) -> bool:
	for k in found:
		if at(k) == i:
			return true
	return false


## The ring runs on by itself: one whole day in a breath, seen from above.
func _open(p: Player) -> void:
	p.hold(true)
	Ui.quiet(true)
	done = true
	_spot.enabled = false
	await _wait(0.5)
	_let_go(p)
	p.figure.gaze = _mid + Vector3.UP * 6.0
	var back := Vector3(_mid.x, 0, _mid.z).normalized()
	var from := _az
	p.cam.shot(_eye, world.view(_mid + back * 34.0 + Vector3.UP * 19.0, _mid - back * 60.0 + Vector3.UP * 8.0), 6.2, 54.0)
	Sound.play("ring_all", _mid)
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await World.frame()
		if not is_inside_tree():
			return
		var dt := get_process_delta_time()
		t = minf(1.0, t + dt / 5.6)
		_az = from - TAU * smoothstep(0.0, 1.0, t)
		_ring.rotation.y -= smoothstep(0.0, 0.3, t) * smoothstep(1.0, 0.7, t) * 1.2 * dt
		world.sky.now = _look(_az)
		world.sky.apply()
	world.sky.sweep(world.hour(world.stage()), 6.0)
	solved.emit()
	await _wait(1.3)
	p.figure.gaze = Vector3.INF
	Ui.quiet(false)
	p.hold(false)
	p.cam.release(1.6)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _exit_tree() -> void:
	Sound.loop("gears", 0.0, self)
