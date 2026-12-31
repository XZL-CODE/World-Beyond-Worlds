class_name Player
extends CharacterBody3D
## The traveller: walking, running, jumping, climbing, gliding, swimming, the light pulse, and the abilities of each world.
## Origin at the feet. Collides with layers 1 (land) and 2 (props), is on layer 3.

signal jumped
signal landed(speed: float)
signal pulsed(at: Vector3, reach: float, power: int)
signal fainted

enum Mode {WALK, AIR, GLIDE, SWIM, DASH, FLY, RIDE, CLIMB}

const Feet := preload("res://core/player/player_feet.gd")
const Wall := preload("res://core/player/player_wall.gd")
const STATES: Array[String] = ["walk", "air", "glide", "swim", "dash", "fly", "ride", "climb"]

const RISE := 20.0                   ## gravity on the way up, on the way down, and up with the key let go
const FALL := 26.0
const CUT := 46.0
const FASTEST_FALL := 30.0
const FORGIVE := 0.12                ## seconds a jump may come too late or too early
const STEP := 0.45
const LEDGE := 1.3
const DEEP := 1.1                    ## water one can no longer stand in
const FLOAT := 1.02                  ## how far the feet hang below the surface
const DASH_SPEED := 16.0
const DASH_TIME := 0.22
const TAKES := 0.2                   ## seconds of pushing against a wall on foot before the hands take hold of it
const GREAT := 0.8                   ## seconds to hold for the great pulse

var world: World
var mode := Mode.WALK
var figure: Figure
var cam: Cam
var held := false                    ## no control: talks and pictures
var seat: Node3D
var pose := ""                       ## how a scene wants them to stand, sit or lie; "" as they move
var lantern := 0.4                   ## how bright the lantern is at rest; 0 while the traveller has none, and then no pulse
var safe := 0.0                      ## seconds during which nothing can hurt
var spot: Spot                       ## what E would do now

var wall: Wall                       ## what the hands hold on to, and how long they last

var _feet: Feet
var _out := false                    ## fainted, not awake again yet
var _run_on := false                 ## gamepads: a click keeps running
var _stick_was := false
var _off_ground := 0.0               ## seconds since the feet last had ground
var _jump_early := INF               ## seconds since jump was pressed
var _own_jump := false               ## going up by the legs, so letting go cuts it short
var _leaps := 0                      ## leaps in the air since the feet or the hands last had hold
var _dashed := false                 ## and the dash
var _dash := 0.0
var _dash_wait := 0.0
var _dash_dir := Vector3.FORWARD
var _gale_wait := 0.0
var _open_free := 0.0                ## the umbrella stays open by itself: just called a gale
var _fall := 0.0                     ## speed downward just before touching ground
var _steep := 0.0                    ## seconds on ground too steep to stand on
var _wedged := 0.0                   ## seconds hanging between rocks without falling
var _press := 0.0                    ## seconds pushing against something
var _climb := -1.0                   ## 0..1 while scrambling over a ledge
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_secs := 0.4
var _climb_then := Mode.WALK         ## and what one does after it
var _leaning := 0.0                  ## seconds pushing against something too steep to walk on
var _lift := 0.0                     ## rising air told of since the last frame
var _middle := Vector3.ZERO          ## and what way its middle lies
var _still := false                  ## and whether it does not rise at all, see Updraft.still
var _surface := -INF
var _depth := 0.0
var _stroke := 0.0
var _reach := 0.0
var _charge := -1.0                  ## seconds the pulse has been held
var _pulse_wait := 0.0
var _flash := 0.0
var _faint := 0.0
var _glow := 0.4
var _umbrella := 0.0
var _hint := ""
var _wind := 0.0


func _init() -> void:
	name = "Player"
	collision_layer = 4
	collision_mask = 3
	process_priority = 10
	floor_max_angle = deg_to_rad(58)     # single stones may be steep; _walk() looks at the slope as a whole
	floor_snap_length = 0.4
	floor_constant_speed = true
	wall_min_slide_angle = 0.0
	max_slides = 5
	var c := CollisionShape3D.new()
	var k := CapsuleShape3D.new()
	k.radius = 0.28
	k.height = 1.5
	c.shape = k
	c.position.y = 0.75
	add_child(c)
	figure = Figure.traveller()
	add_child(figure)
	figure.weave(Game.threads())
	if figure.has_signal("stepped"):
		figure.connect("stepped", _on_step)
	cam = Cam.new()
	cam.player = self
	cam.top_level = true
	add_child(cam)
	_feet = Feet.new(self)
	wall = Wall.new(self, _feet)


func _ready() -> void:
	if world:
		_feet.land = world.land
	if Game.flame <= 0:
		Game.heal(99)                    # the journey was left in the middle of a faint
	cam.make_current()


func _exit_tree() -> void:
	Sound.loop("glide", 0.0)
	Ui.hint("")


func _process(delta: float) -> void:
	if mode == Mode.RIDE and is_instance_valid(seat):
		global_transform = seat.get_global_transform_interpolated().orthonormalized()
	_glow = lerpf(_glow, lantern + (0.4 * _charge / GREAT if _charge > 0.0 else 0.0), 1.0 - exp(-delta * 3.0))
	figure.show_thing("lantern", _glow)
	_umbrella = move_toward(_umbrella, 1.0 if mode == Mode.GLIDE else 0.0, delta * 6.0)
	figure.show_thing("umbrella", _umbrella)
	var gust := clampf(velocity.length() / 16.0, 0.25, 1.0) if mode in [Mode.GLIDE, Mode.FLY] else 0.0
	_wind = lerpf(_wind, gust, 1.0 - exp(-delta * 5.0)) if gust > 0.0 or _wind > 0.02 else 0.0
	Sound.loop("glide", _wind)
	if world and world.post:
		_flash = move_toward(_flash, 0.0, delta * 1.6)
		_faint = lerpf(_faint, 0.5 if Game.flame <= 1 else 0.0, 1.0 - exp(-delta * 1.2))
		world.post.faint = maxf(_faint, _flash)


func _physics_process(delta: float) -> void:
	safe = maxf(0.0, safe - delta)
	_dash_wait = maxf(0.0, _dash_wait - delta)
	_gale_wait = maxf(0.0, _gale_wait - delta)
	_pulse_wait = maxf(0.0, _pulse_wait - delta)
	_open_free = maxf(0.0, _open_free - delta)
	wall.away = maxf(0.0, wall.away - delta)
	figure.position.y *= exp(-delta * 13.0)
	_offer()
	if mode == Mode.RIDE:
		if not is_instance_valid(seat):
			ride(null)
		_lift = 0.0
		return
	var hands := not (held or _out)
	var m := Keys.move() if hands else Vector2.ZERO
	var aim := Vector3(m.x, 0, -m.y).rotated(Vector3.UP, cam.yaw)
	var turned := rotation.y
	if hands:
		_light(delta)
		_abilities(aim)
	if hands and Keys.hit("jump"):
		_jump_early = 0.0
	var rushing := mode == Mode.DASH
	if hands and Keys.let_go("jump"):
		_open_free = 0.0
	_feel_water()
	if _climb >= 0.0:
		_scramble(delta)
	else:
		match mode:
			Mode.WALK, Mode.AIR: _walk(delta, aim, m, hands)
			Mode.CLIMB: wall.go(delta, m, hands)
			Mode.GLIDE: _glide(delta, m, hands)
			Mode.SWIM: _swim(delta, aim, m, hands)
			Mode.DASH: _rush(delta)
			Mode.FLY: _fly(delta, m, hands)
	if not rushing:
		_jump_early += delta             # a jump pressed during a dash waits for its end
	_lift = 0.0
	_pose(delta, angle_difference(turned, rotation.y) / delta)


## ------------------------------------------------------------------ on foot and in the air

func _walk(delta: float, aim: Vector3, m: Vector2, hands: bool) -> void:
	var on_ground := is_on_floor() and velocity.y < 1.0
	var flat := Vector3(velocity.x, 0, velocity.z)
	var top := _speed(aim)
	if on_ground:
		_off_ground = 0.0
		_leaps = 0
		_dashed = false
		var n := _feet.normal(get_last_slide_collision().get_collider() if get_slide_collision_count() else null, world.terrain.collider if world else null)
		_steep = _steep + delta if n.y < Feet.STEEP else 0.0
		var down := Vector3(n.x, 0, n.z)
		if _steep > 0.12:
			# too steep: feet find no hold, only the direction of the slide can be steered
			down = down.normalized()
			var want := aim * top * 0.5
			want -= down * minf(0.0, want.dot(down))
			if _leaning > 0.0:           # the hands are about to take hold
				flat = flat.move_toward(want, 27.0 * delta)
			else:
				flat = flat.move_toward(want + down * 6.0, 16.0 * delta)
		else:
			top *= 1.0 + 0.4 * minf(0.0, down.dot(aim))
			top *= lerpf(1.0, 0.6, clampf((_depth - 0.2) / 0.9, 0.0, 1.0))
			flat = flat.move_toward(aim * top, (27.0 if aim.length() > 0.05 else 32.0) * delta)
			wall.rest(delta)
		velocity = flat
	else:
		_off_ground += delta
		_steep = 0.0
		var g := FALL if velocity.y < 0.0 else (CUT if _own_jump and not (hands and Keys.down("jump")) else RISE)
		velocity.y = maxf(velocity.y - g * delta, -FASTEST_FALL)
		if is_on_wall() and get_wall_normal().y > 0.15:
			velocity.y = maxf(velocity.y, -10.0)
		if aim.length() > 0.05:
			var most := maxf(top, minf(flat.length(), top * 1.6))
			flat = flat.move_toward(aim * most, 15.0 * delta)
		else:
			flat = flat.move_toward(Vector3.ZERO, 2.5 * delta)
		velocity.x = flat.x
		velocity.z = flat.z
	if velocity.y <= 0.0:
		_own_jump = false
	_face(aim, 13.0 if on_ground else 6.0, delta)
	if _jump_early <= FORGIVE and _off_ground <= FORGIVE:
		_jump()
	elif not on_ground and hands:
		if _jump_early == 0.0 and _leaps < Game.leaps() and (velocity.y > 0.0 or _clear() > 0.4):
			_leap(aim)
		elif _wants_wings():
			_open()
			return
	_fall = -velocity.y
	var was := global_position
	move_and_slide()
	_get_over(was, flat, aim, delta)
	if mode == Mode.DASH or _climb >= 0.0 or hands and _take_hold(aim, m, was, delta):
		return
	if is_on_floor():
		if mode == Mode.AIR:
			mode = Mode.WALK
			_land()
	elif _off_ground > FORGIVE:
		mode = Mode.AIR
		# caught between rocks: that counts as standing, so one can always jump out
		_wedged = _wedged + delta if get_position_delta().length() < 0.25 * delta else 0.0
		if _wedged > 0.12:
			_off_ground = 0.0


func _speed(aim: Vector3) -> float:
	var stick := Input.is_joy_button_pressed(Keys.joy, JOY_BUTTON_LEFT_STICK) and Keys.playing()
	if stick and not _stick_was:
		_run_on = not _run_on            # a click of the stick keeps running; the button is for as long as it is held
	_stick_was = stick
	if aim.length() < 0.1 or not Keys.pad:
		_run_on = false
	return Game.run_speed() if _run_on or Keys.down("sprint") else Game.walk_speed()


## Whoever pushes against something too steep to stand on takes hold of it: in the air at once, on foot after a moment. Steps and ledges
## come first, see _get_over().
func _take_hold(aim: Vector3, m: Vector2, was: Vector3, delta: float) -> bool:
	var standing := _off_ground <= FORGIVE
	var n := Vector3.ZERO
	if aim.length() > 0.5:
		var dir := aim.normalized()
		if is_on_wall() and Vector3(get_wall_normal().x, 0, get_wall_normal().z).normalized().dot(dir) < (-0.72 if standing else -0.5) and get_wall_normal().y < Feet.STEEP:
			n = get_wall_normal()
		if n == Vector3.ZERO and is_on_floor():
			var lie := _feet.normal(get_last_slide_collision().get_collider() if get_slide_collision_count() else null, world.terrain.collider if world else null)
			if lie.y < Feet.STEEP and Vector3(lie.x, 0, lie.z).normalized().dot(dir) < -0.45:
				n = lie
		elif standing and n != Vector3.ZERO and (global_position - was).dot(dir) > 0.5 * _speed(aim) * delta:
			n = Vector3.ZERO                 # one gets past it
	if n == Vector3.ZERO:
		_leaning = maxf(0.0, _leaning - delta * 2.0)
		return false
	_leaning += delta
	if standing and _leaning < TAKES or not standing and velocity.y > 3.0:      # a jump is not cut short before it is spent
		return false
	if not _grab(n, m):
		_leaning = 0.0
		return false
	return true


func _grab(n: Vector3, m: Vector2) -> bool:
	if not wall.grab(n, m):
		return false
	if mode == Mode.GLIDE:
		Sound.play("umbrella_close", global_position)
	mode = Mode.CLIMB
	velocity = Vector3.ZERO
	_leaning = 0.0
	_press = 0.0
	_steep = 0.0
	_leaps = 0
	_dashed = false
	_own_jump = false
	_open_free = 0.0
	Sound.play("step_rock", global_position, -4.0)
	return true


## Off the wall and into the air. The hands take nothing for so many seconds, or one would hang there again at once.
func _let_go(seconds: float) -> void:
	mode = Mode.AIR
	velocity = Vector3.ZERO
	_off_ground = INF
	_leaps = 0
	_dashed = false
	wall.away = seconds


## The wall has become ground.
func _stand_up() -> void:
	mode = Mode.WALK
	_off_ground = 0.0
	_steep = 0.0
	velocity = Vector3(velocity.x, 0, velocity.z)


## Down the wall into the water.
func _drop_in() -> void:
	mode = Mode.SWIM
	Sound.play("swim", global_position)
	Fx.burst("ripple", Vector3(global_position.x, _surface, global_position.z))


## Up steps without noticing, and over ledges with a scramble.
func _get_over(was: Vector3, flat: Vector3, aim: Vector3, delta: float) -> void:
	var fast := flat.length()
	if not is_on_wall() or fast < 0.3 and aim.length() < 0.1:
		_press = 0.0
		return
	var dir := aim.normalized() if aim.length() > 0.1 else flat / fast
	var gone := (global_position - was).dot(dir)
	var owed := maxf(fast, 1.5) * delta
	if gone > owed * 0.7:
		_press = 0.0
		return
	if _off_ground <= FORGIVE and _steep <= 0.12:
		var to := _feet.rise(global_position, dir, STEP, maxf(owed - gone, 0.08))
		if to != Vector3.INF and to.y > global_position.y + 0.005:
			figure.position.y -= to.y - global_position.y
			global_position = to
			velocity.x = flat.x
			velocity.z = flat.z
			_press = 0.0
			return
	_press += delta
	if aim.length() > 0.3 and aim.normalized().dot(-get_wall_normal()) > 0.35 and (_press > 0.1 or mode == Mode.AIR):
		if _try_ledge(dir, LEDGE, 0.42):
			return
	if _press > 0.15 and _off_ground <= FORGIVE and _steep <= 0.12:
		var past := _feet.over(global_position, dir, STEP, 0.6)
		if past != Vector3.INF:
			_climb_onto(past, 0.2)
			return
	if _press > 0.3 and aim.length() > 0.3 and _jammed():
		_wriggle(dir)


## Between two faces of rock, so that sliding along one runs into the other.
func _jammed() -> bool:
	var first := Vector3.ZERO
	var rock := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		rock = rock or _press > 0.9 or (world and c.get_collider() == world.terrain.collider)
		var n := c.get_normal()
		if n.y > 0.6:
			continue
		if first != Vector3.ZERO and first.dot(n) < 0.8:
			return rock
		first = n
	return false


## Out of a cleft: the nearest foothold ahead or to the sides.
func _wriggle(dir: Vector3) -> void:
	_press = 0.0
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var to := _feet.rise(global_position, dir.rotated(Vector3.UP, turn), LEDGE, 0.5, 0.5)
		if to != Vector3.INF and world.land.normal_at(to.x, to.z).y > 0.64:
			_climb_onto(to, 0.35)
			return


func _try_ledge(dir: Vector3, reach: float, seconds: float, least := 0.2) -> bool:
	var to := _feet.ledge(global_position, dir, reach)
	if to == Vector3.INF and mode == Mode.SWIM:
		to = _feet.ledge(global_position, dir, reach + 0.8, 1.2)      # wet rock: whatever foothold is near
	if to == Vector3.INF or to.y - global_position.y < least:
		return false
	rotation.y = atan2(-dir.x, -dir.z)
	_climb_onto(to, lerpf(0.22, seconds, clampf((to.y - global_position.y) / reach, 0.0, 1.0)))
	return true


func _climb_onto(to: Vector3, seconds: float, then := Mode.WALK) -> void:
	_climb = 0.0
	_climb_then = then
	_climb_from = global_position
	_climb_to = to
	_climb_secs = seconds
	_press = 0.0
	Sound.play("jump", global_position, -8.0)


func _scramble(delta: float) -> void:
	_climb = minf(1.0, _climb + delta / _climb_secs)
	var up := smoothstep(0.0, 0.75, _climb)
	var over := smoothstep(0.35, 1.0, _climb)
	velocity = Vector3(0, (_climb_to.y - _climb_from.y) / _climb_secs, 0)
	global_position = Vector3(lerpf(_climb_from.x, _climb_to.x, over), lerpf(_climb_from.y, _climb_to.y, up), lerpf(_climb_from.z, _climb_to.z, over))
	if _climb >= 1.0:
		_climb = -1.0
		mode = _climb_then
		if mode == Mode.CLIMB:
			velocity = Vector3.ZERO
			return
		_off_ground = 0.0
		velocity = facing() * Game.walk_speed() * 0.7


func _jump() -> void:
	var up := Vector3.ZERO
	if _steep > 0.12:
		var n := get_floor_normal()
		up = Vector3(n.x, 0, n.z).normalized() * 3.0
	velocity = Vector3(velocity.x, _spring(Game.jump_height()), velocity.z) + up
	_own_jump = true
	_jump_early = INF
	_off_ground = INF
	_wedged = 0.0
	mode = Mode.AIR
	Sound.play("jump", global_position)
	jumped.emit()


## Speed that carries this high: a frame of it is spent before gravity first pulls.
func _spring(height: float) -> float:
	return sqrt(2.0 * RISE * height) - RISE * 0.5 / Engine.physics_ticks_per_second


## Once more in the air. Every further one sounds higher and opens a wider ring.
func _leap(aim: Vector3) -> void:
	_leaps += 1
	wall.leapt()
	_jump_early = INF
	var up := _spring(Game.jump_height() * 1.1)
	_own_jump = up > velocity.y            # whatever throws one up faster than that goes on throwing
	velocity.y = maxf(velocity.y, up)
	var flat := Vector3(velocity.x, 0, velocity.z)
	if aim.length() > 0.1:
		flat = aim * maxf(flat.length(), Game.walk_speed())
	velocity.x = flat.x
	velocity.z = flat.z
	Sound.play("leap", global_position, 0.0, pow(2.0, (_leaps - 1) * 4.0 / 12.0))
	if _leaps == 1:
		Fx.ring(global_position, 1.3, Color(1.0, 0.86, 0.6), 0.4)
		Fx.burst("light", global_position)
	else:
		Fx.ring(global_position, 1.9, Color(0.86, 0.93, 1.0), 0.5)
		Fx.burst("feathers", global_position, {amount = 0.5, size = 0.7})
	jumped.emit()


func _land() -> void:
	landed.emit(_fall)
	if _fall < 3.0:
		return
	Sound.play("land", global_position, lerpf(-12.0, 2.0, clampf(_fall / 18.0, 0.0, 1.0)))
	if _fall > 8.0:
		Fx.burst("dust", global_position)
	if _fall > 15.0:
		velocity.x *= 0.4
		velocity.z *= 0.4
		cam.shake(clampf(_fall / 60.0, 0.2, 0.5), 0.3)


## ------------------------------------------------------------------ under the umbrella

## Jump is held in the air, with room below; from the jump itself only once it is spent.
func _wants_wings() -> bool:
	var fly := Game.can("fly")
	if not (fly or Game.can("glide")) or not (Keys.down("jump") or _open_free > 0.0):
		return false
	if (_lift > 0.0 and not _still) or _open_free > 0.0:
		return true
	if fly:
		return _off_ground > 0.25 and (velocity.y < 1.0 or _jump_early == 0.0) and _clear() > 0.4      # also with a steep rock close below: they carry one up along it
	if _jump_early == 0.0:
		return _clear() > 0.7
	return _off_ground > 0.25 and velocity.y < -4.0 and _clear() > 1.2


## Metres of air under the feet, to the ground or the water.
func _clear() -> float:
	return minf(_feet.drop(4.0), global_position.y - _surface)


func _open() -> void:
	_own_jump = false
	if Game.can("fly"):
		mode = Mode.FLY
		Sound.play("fly", global_position)
		return
	mode = Mode.GLIDE
	# the fall fills the umbrella and becomes speed ahead
	var flat := Vector3(velocity.x, 0, velocity.z)
	var ahead := facing() if flat.length() < 1.0 else flat.normalized()
	flat = ahead * minf(flat.length() + maxf(0.0, -velocity.y) * 0.3, Game.glide_speed() * 1.35)
	velocity = Vector3(flat.x, velocity.y * 0.6, flat.z)
	Sound.play("umbrella_open", global_position)


func _shut() -> void:
	if mode == Mode.GLIDE:
		Sound.play("umbrella_close", global_position)
	mode = Mode.AIR
	_off_ground = INF
	_open_free = 0.0


func _glide(delta: float, m: Vector2, hands: bool) -> void:
	if not hands or not (Keys.down("jump") or _open_free > 0.0):
		_shut()
		return
	var best := Game.glide_speed()
	var want := best * (0.97 + 0.07 * maxf(0.0, m.y) - 0.42 * maxf(0.0, -m.y))
	if _lift > 0.0 and _still:
		want *= 0.25 if m.length() > 0.2 and facing().dot(_middle) > 0.0 else 0.08      # as far as the middle of it, and there down
	elif _lift > 0.0:
		want *= 0.5 if m.length() > 0.2 else 0.15      # rising air is a place to linger
	var heading := lerp_angle(rotation.y, cam.yaw - m.x * 1.15, 1.0 - exp(-delta * 2.2))
	rotation.y = rotate_toward(rotation.y, heading, 1.9 * delta)
	var fast := Vector2(velocity.x, velocity.z).length()
	fast = move_toward(fast, want, (6.0 if fast < want else (12.0 if _lift > 0.0 else 3.0)) * delta)
	var sink := Game.sink_speed() * (1.0 + 0.25 * maxf(0.0, -m.y))
	# speed above the glide's own carries upward until it is spent
	var up := -sink + clampf(fast - best * 1.05, 0.0, 6.0) * 0.55
	if _lift > 0.0:
		up = -sink if _still else _lift - sink * 0.5
	velocity.y = lerpf(velocity.y, up, 1.0 - exp(-delta * (3.5 if _lift > 0.0 else 5.0)))
	var ahead := facing()
	# rising air holds its guest: one need only hold on, all the way up. Whoever pushes forward is let go
	var hold := (_middle * 1.5).limit_length(5.0) if _lift > 0.0 and m.y < 0.2 else Vector3.ZERO
	velocity.x = ahead.x * fast + hold.x
	velocity.z = ahead.z * fast + hold.z
	_fall = -velocity.y
	move_and_slide()
	velocity -= hold
	if is_on_wall() and ahead.dot(-get_wall_normal()) > 0.35 and _try_ledge(ahead, LEDGE, 0.42):
		Sound.play("umbrella_close", global_position)
	elif is_on_wall() and m.y > 0.5 and _lift <= 0.0 and ahead.dot(-get_wall_normal()) > 0.5 and _grab(get_wall_normal(), m):
		pass
	elif is_on_floor():
		_shut()
		mode = Mode.WALK
		_off_ground = 0.0
		_land()


## Called every physics frame by rising air while the traveller is in it.
func lift(strength: float, middle: Vector3, still := false) -> void:
	if strength > _lift:                 # where two of them meet the stronger one carries
		_lift = strength
		_middle = middle
		_still = still


func _fly(delta: float, m: Vector2, hands: bool) -> void:
	if not hands or not (Keys.down("jump") or _open_free > 0.0):
		_shut()
		return
	var b := Basis(Vector3.UP, cam.yaw) * Basis(Vector3.RIGHT, cam.pitch + 0.12)
	var dir := (b * Vector3(m.x, 0, -m.y)).limit_length(1.0) if m.length() > 0.1 else -b.z
	var fast := Game.fly_speed() * (1.6 if Keys.down("sprint") else 1.0)
	if m.length() < 0.1:
		# the air bears whoever only holds on, going nowhere: a slow climb. So one can stop in the sky, look round, and come down where one means to
		velocity = velocity.move_toward(Vector3.UP * (maxf(_lift, 1.5) + 1.0), 34.0 * delta)
	else:
		velocity = velocity.move_toward(dir * fast + Vector3.UP * _lift * 0.5, 34.0 * delta)
		_face(Vector3(dir.x, 0, dir.z), 6.0, delta)
	_fall = -velocity.y
	move_and_slide()
	if is_on_floor() and dir.y < 0.1:
		_shut()
		mode = Mode.WALK
		_off_ground = 0.0
		_land()


## ------------------------------------------------------------------ dash, gale, pulse

func _abilities(aim: Vector3) -> void:
	if Game.can("dash") and _dash_wait <= 0.0 and not _dashed and _climb < 0.0 and mode in [Mode.WALK, Mode.AIR, Mode.GLIDE] and Keys.hit("sprint"):
		_dash_dir = aim.normalized() if aim.length() > 0.1 else facing()
		_dashed = mode != Mode.WALK
		mode = Mode.DASH
		_dash = DASH_TIME
		_dash_wait = 1.2 + DASH_TIME
		safe = maxf(safe, DASH_TIME + 0.08)
		rotation.y = atan2(-_dash_dir.x, -_dash_dir.z)
		cam.kick(1.0)
		Sound.play("dash", global_position)
		Fx.burst("dust" if is_on_floor() else "light", global_position)
	if Game.can("gale") and _gale_wait <= 0.0 and mode != Mode.SWIM and Keys.hit("ability"):
		_gale()


func _rush(delta: float) -> void:
	_dash -= delta
	velocity = _dash_dir * DASH_SPEED
	var was := global_position
	move_and_slide()
	_get_over(was, _dash_dir * DASH_SPEED, _dash_dir, delta)
	if _climb >= 0.0:
		return
	if _dash <= 0.0:
		mode = Mode.WALK if is_on_floor() else Mode.AIR
		_off_ground = 0.0 if is_on_floor() else INF
		velocity = _dash_dir * Game.run_speed() * 1.3


func _gale() -> void:
	_gale_wait = 6.0
	var u := world.updraft(global_position + Vector3.DOWN * 0.3, 2.8, 16.0, 11.0)
	var t := u.create_tween()
	t.tween_callback(u.set.bind("on", false)).set_delay(3.6)
	t.tween_callback(u.queue_free).set_delay(1.2)
	velocity.y = maxf(velocity.y, 0.0) + 9.0
	_own_jump = false
	_off_ground = INF
	mode = Mode.AIR
	wall.away = 0.6
	_open_free = 1.6
	Sound.play("gale", global_position)
	Fx.burst("mist", global_position)


func _light(delta: float) -> void:
	if lantern <= 0.0:
		return
	if Keys.hit("pulse") and _pulse_wait <= 0.0:
		_pulse(1.0, 1)
		_charge = 0.0
	if _charge < 0.0:
		return
	if not Keys.down("pulse"):
		_charge = -1.0
		return
	var was := _charge
	_charge += delta
	if was < 0.25 and _charge >= 0.25:
		Sound.play("charge", global_position)
		figure.play("charge")
	if _charge >= GREAT:
		_charge = -1.0
		_pulse(1.65, 3)


## A ring of light: the tap's own, or the great one.
func _pulse(wider: float, stronger: int) -> void:
	_pulse_wait = 0.6
	var reach := Game.pulse_reach() * wider
	var at := global_position + Vector3.UP * 0.5
	Fx.ring(global_position + Vector3.UP * 0.15, reach, Color(1.0, 0.72, 0.36), 0.45 + 0.2 * wider)
	Fx.burst("light", at)
	Sound.play("pulse_big" if stronger > 1 else "pulse", at)
	_glow = 1.0 if stronger > 1 else 0.85
	figure.play("pulse")
	if stronger > 1:
		cam.shake(0.18, 0.3)
	pulsed.emit(at, reach, Game.pulse_power() * stronger)


## ------------------------------------------------------------------ water

func _feel_water() -> void:
	_surface = world.water_at(global_position) if world else -INF
	_depth = maxf(0.0, _surface - world.land.y_at(global_position.x, global_position.z)) if _surface > -100.0 else 0.0
	if mode in [Mode.SWIM, Mode.CLIMB] or _climb >= 0.0 or _depth <= DEEP or global_position.y > _surface - FLOAT or velocity.y > 2.0:
		return
	var hard := -velocity.y > 3.0 or mode in [Mode.GLIDE, Mode.FLY, Mode.DASH]
	mode = Mode.SWIM
	_open_free = 0.0
	velocity.y *= 0.35
	var at := Vector3(global_position.x, _surface, global_position.z)
	Fx.burst("splash" if hard else "ripple", at)
	Sound.play("splash" if hard else "swim", at)


func _swim(delta: float, aim: Vector3, m: Vector2, hands: bool) -> void:
	if _surface < -100.0:             # beyond the edge of the water
		mode = Mode.WALK
		_off_ground = 0.0
		return
	_leaps = 0
	_dashed = false
	_off_ground = INF
	wall.rest(delta)
	var fast := 2.4 * Game.walk_speed() / 4.2 * (1.45 if hands and Keys.down("sprint") else 1.0)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(aim * fast, 7.0 * delta)
	var below := _surface - FLOAT - global_position.y
	velocity = Vector3(flat.x, clampf(velocity.y + (below * 26.0 - velocity.y * 6.0) * delta, -9.0, 4.0), flat.z)
	_face(aim, 5.0, delta)
	if _jump_early <= FORGIVE and below < 0.4:
		_jump_early = INF
		velocity.y = 11.0 if Game.can("fly") and Keys.down("jump") else 5.2      # high enough for wings to open
		mode = Mode.AIR
		_own_jump = false
		Fx.burst("splash", Vector3(global_position.x, _surface, global_position.z))
		Sound.play("splash", global_position, -6.0)
	move_and_slide()
	_stroke -= delta * flat.length() / 2.4
	if _stroke <= 0.0 and mode == Mode.SWIM:
		_stroke = 1.0
		Sound.play("swim", global_position, -6.0)
		Fx.burst("ripple", Vector3(global_position.x, _surface, global_position.z))
	_reach -= delta
	if aim.length() > 0.3 and mode == Mode.SWIM and (_reach <= 0.0 or is_on_wall()):
		# a deck or a gunwale hangs over the water, so there is nothing to bump into: feel for it now and then
		_reach = 0.1
		if _try_ledge(aim.normalized(), LEDGE + FLOAT + 0.3, 0.7, FLOAT - 0.3):
			Sound.play("splash", global_position, -8.0)
			return
	var against := is_on_wall() and aim.length() > 0.5 and aim.normalized().dot(-Vector3(get_wall_normal().x, 0, get_wall_normal().z).normalized()) > 0.6
	_leaning = _leaning + delta if against else 0.0
	if _leaning > TAKES and mode == Mode.SWIM and hands:
		if _grab(get_wall_normal(), m):
			return
		_leaning = 0.0
	if mode == Mode.SWIM and (_depth < DEEP - 0.08 or (is_on_floor() and global_position.y > _surface - FLOAT + 0.05)):
		mode = Mode.WALK
		_off_ground = 0.0


## ------------------------------------------------------------------ what others do to the traveller

## Puts the traveller somewhere, at rest, with the camera behind; a few steps off in plain sight (cut = false) it follows by itself.
func warp(at: Vector3, yaw := 0.0, cut := true) -> void:
	global_position = at
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	if mode != Mode.RIDE:
		mode = Mode.WALK
	_climb = -1.0
	_leaning = 0.0
	_charge = -1.0
	_off_ground = 0.0
	_jump_early = INF
	_open_free = 0.0
	figure.position.y = 0.0
	reset_physics_interpolation()
	if cut:
		cam.yaw = yaw
		cam.settle()


func hold(on: bool) -> void:
	held = on
	if on:
		_charge = -1.0


## Sits on something that moves until ride(null).
func ride(on: Node3D) -> void:
	if on == null and mode != Mode.RIDE:
		return
	seat = on
	velocity = Vector3.ZERO
	_climb = -1.0
	_charge = -1.0
	figure.position.y = 0.0
	if on:
		mode = Mode.RIDE
		figure.state = "ride"
		figure.speed = 0.0
		figure.climb = 0.0
		figure.lean = Vector2.ZERO
		# a seat is followed every drawn frame, whatever it is moved by
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		global_transform = on.global_transform.orthonormalized()
	else:
		mode = Mode.AIR
		_off_ground = INF
		_hint = ""
		Ui.hint("")                      # what the seat offered
		rotation = Vector3(0, rotation.y, 0)
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	reset_physics_interpolation()


func hurt(amount: int, from: Vector3) -> void:
	if safe > 0.0 or held or _out or mode == Mode.RIDE:
		return
	safe = 1.2
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else -facing()
	velocity = away * 7.0 + Vector3.UP * 4.5
	_climb = -1.0
	_charge = -1.0
	_own_jump = false
	_off_ground = INF
	mode = Mode.AIR
	_flash = 0.9
	Game.hurt(amount)
	figure.play("hurt")
	cam.shake(0.45, 0.35)
	Sound.play("hurt", global_position)
	Fx.burst("ink", global_position + Vector3.UP * 0.9)
	if Game.flame <= 0:
		_pass_out()


## The flame is out: the picture goes to paper, and the traveller wakes at the last lamp.
func _pass_out() -> void:
	_out = true
	fainted.emit()
	Sound.play("faint", global_position)
	await _paper(1.0, 1.5)
	var t := world.arrival()
	if world.lamps.has(Game.lamp):
		t = world.lamps[Game.lamp].seat()
	warp(t.origin, t.basis.get_euler().y)
	Game.heal(99)
	_faint = 0.0
	_flash = 0.0
	Sound.play("wake", global_position)
	await _paper(0.0, 1.8)
	safe = 1.2
	_out = false
	world.tip("faint")


func _paper(to: float, seconds: float) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(world.post, "paper", to, seconds)
	await t.finished


## A throw: springs, gusts.
func push(v: Vector3) -> void:
	velocity += v
	if v.y > 1.0:
		_own_jump = false
		_leaps = 0
		_dashed = false
		_climb = -1.0
		_off_ground = INF
		if mode in [Mode.WALK, Mode.SWIM, Mode.DASH, Mode.GLIDE, Mode.CLIMB]:
			mode = Mode.AIR


func facing() -> Vector3:
	return -global_basis.z


## ------------------------------------------------------------------ what it looks and sounds like

func _face(aim: Vector3, quick: float, delta: float) -> void:
	if aim.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-aim.x, -aim.z), 1.0 - exp(-delta * quick))


func _pose(delta: float, turning: float) -> void:
	var real := get_position_delta() / delta
	var fast := Vector2(velocity.x, velocity.z).length()
	var quicker := (fast - figure.speed) / delta
	figure.speed = minf(fast, Vector2(real.x, real.z).length() + 0.5)
	figure.climb = velocity.y if _climb >= 0.0 or mode != Mode.WALK else real.y
	figure.grounded = _climb < 0.0 and mode == Mode.WALK and _off_ground <= FORGIVE
	figure.state = pose if pose != "" else ("kneel" if _out and is_on_floor() else ("air" if _climb >= 0.0 and mode != Mode.CLIMB else STATES[mode]))
	if mode == Mode.CLIMB:
		figure.crawl = wall.pace if _climb < 0.0 else Vector2(0, 1.5)
		figure.slope = asin(clampf(wall.n.y, -0.9, 0.9))
		figure.bumps = wall.bumps()
	var swing := Vector2(clampf(-turning / 4.0, -1.0, 1.0) * clampf(fast / 6.0, 0.0, 1.0), clampf(quicker / 30.0, -1.0, 1.0))
	figure.lean = figure.lean.lerp(swing, 1.0 - exp(-delta * 9.0))
	if mode == Mode.CLIMB:
		figure.gaze = Vector3.INF
	elif not held:
		figure.gaze = spot.global_position + Vector3.UP * 0.6 if spot else Vector3.INF


## Finds what E would do here, shows it, and does it.
func _offer() -> void:
	var able := not held and not _out and mode in [Mode.WALK, Mode.AIR, Mode.SWIM, Mode.CLIMB] and Keys.playing()
	spot = Spot.best(global_position, facing()) if able else null
	var label := spot.label if spot else ("ui.use.let_go" if able and mode == Mode.CLIMB else "")
	if label != _hint:
		_hint = label
		Ui.hint(label)
	if spot and Keys.hit("use"):
		spot.use()
	elif able and mode == Mode.CLIMB and _climb < 0.0 and Keys.hit("use"):
		_let_go(0.7)
		Sound.play("step_rock", global_position, -6.0, 0.9)


func _on_step(left: bool) -> void:
	if mode == Mode.CLIMB:
		_on_hold(left)
		return
	if world == null or mode != Mode.WALK or not is_on_floor():
		return
	var under: Object = get_last_slide_collision().get_collider() if get_slide_collision_count() else null
	var on := "water" if _depth > 0.08 and global_position.y < _surface else world.footing(global_position, under)
	Sound.play("step_" + on, global_position, lerpf(-11.0, -3.0, clampf(figure.speed / 7.5, 0.0, 1.0)))
	if on == "water":                     # a story may call the ground water where the world knows of none
		Fx.burst("ripple", Vector3(global_position.x, maxf(_surface, global_position.y), global_position.z))


## A hand has found a new hold.
func _on_hold(left: bool) -> void:
	if world == null or wall.slipping:
		return
	Sound.play("step_rock", global_position, -9.0, 1.08)
	if left:
		Fx.burst("dust", figure.point("left"), {amount = 0.12, size = 0.35, speed = 0.5})
