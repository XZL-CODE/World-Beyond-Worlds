class_name Shade
extends CharacterBody3D
## An ink blot with two pale eyes. Drifts, notices, follows, lunges; comes apart in the traveller's light.

signal gone(shade: Shade)

enum Does {DRIFT, NOTICE, FOLLOW, GATHER, LUNGE, BACK, REEL, FADE}

const SEES := 14.0                   ## metres at which it notices the traveller
const LEASH := 26.0                  ## metres from home at which it gives up
const LUNGES := 3.0                  ## metres from which it lunges
const KEPT_OFF := 8.0                ## metres a lit lamp keeps it away
const CIRCLE := 4.8                  ## metres at which those that wait their turn go round
const SPEED := 3.5
const SLEEPS := 110.0                ## metres beyond which it does nothing
const FACE := 1.4                    ## metres up a metre along: a rock face, where they do not go
const BOX := Vector3(2.1, 1.96, 2.1)

static var all: Array[Shade] = []
static var _box: BoxMesh
static var _turns: Array[Shade] = [] ## those that may attack now, two at most

var world: World
var home := Vector3.ZERO
var roam := 9.0
var life := 2
var strength := 0                    ## each step: one more life and a little more speed
var does := Does.DRIFT

var _t := 0.0                        # seconds in what it does now
var _rest := 1.0                     # seconds until it wants to attack again
var _calm := 0.0                     # seconds in which it takes no notice of anyone
var _to := Vector3.ZERO              # where it drifts to
var _way := Vector3.ZERO             # direction of a lunge or a recoil
var _side := 1.0
var _touched := false
var _heard: Player
var _quick := 1.0
var _look: MeshInstance3D
var _open := 0.6
var _alarm := 0.0
var _gather := 0.0
var _hurt := 0.0
var _apart := 0.0
var _blink := 3.0
var _phase := 0.0


func _init() -> void:
	name = "Shade"
	collision_layer = 8
	collision_mask = 2
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var c := CollisionShape3D.new()
	var k := CapsuleShape3D.new()
	k.radius = 0.34
	k.height = 1.1
	c.shape = k
	c.position.y = 0.6
	add_child(c)
	if _box == null:
		_box = BoxMesh.new()
		_box.size = BOX
	_look = Quads.show(_box, "shade_spirit", AABB(), 2)
	add_child(_look)


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)
	_turns.erase(self)


func _ready() -> void:
	var more := strength + 2 * (Game.cycle - 1)      # by then one touch of light does twice what it did a round before
	life += more
	_quick = minf(1.0 + 0.1 * more, 1.5)
	_phase = randf()
	_side = 1.0 if randf() < 0.5 else -1.0
	_rest = randf_range(0.4, 1.4)
	_to = home
	rotation.y = randf() * TAU


func _physics_process(delta: float) -> void:
	var p := world.player
	if p != _heard:
		_heard = p
		if p:
			p.pulsed.connect(_on_pulsed)
	var off := p.global_position - global_position if p else Vector3.INF
	visible = off.length_squared() < SLEEPS * SLEEPS
	if not visible:
		_turns.erase(self)
		return
	_t += delta
	_rest -= delta
	_calm -= delta
	var flat := Vector3(off.x, 0, off.z)
	var far := flat.length()
	var toward := flat / maxf(far, 0.01)
	var near := far < 1.0 and absf(off.y) < 1.5
	var go := Vector3.ZERO
	var haste := 2.5
	match does:
		Does.DRIFT:
			var d := _flat(_to - global_position)
			if d.length() < 0.7 or _t > 9.0:
				_to = _somewhere()
				_t = 0.0
			go = d.limit_length() * (0.8 + 0.3 * sin(_phase * 20.0 + _t)) * (2.4 if _lost() else 1.0)
			if _calm < 0.0 and far < SEES and _wants(p, off):
				_do(Does.NOTICE)
				Sound.play("shade_notice", global_position)
		Does.NOTICE:
			haste = 6.0
			if _t > 0.75:
				_do(Does.FOLLOW)
		Does.FOLLOW:
			go = _follow(toward, far)
			if _lost() or far > SEES * 1.5 or not _wants(p, off):
				_give_up()
			elif self in _turns and far < LUNGES and _rest < 0.0:
				_do(Does.GATHER)
				Sound.play("shade_lunge", global_position)
		Does.GATHER:
			haste = 9.0
			go = -toward * 0.5
			_way = toward
			if _t > 0.5:
				_do(Does.LUNGE)
				_touched = false
		Does.LUNGE:
			haste = 14.0
			go = _way * 9.0 * (1.0 - smoothstep(0.32, 0.55, _t))
			if _t > 0.6:
				_back_off()
		Does.BACK:
			go = -toward * 2.6 + toward.cross(Vector3.UP) * _side * 1.4
			if _t > 1.3:
				_do(Does.FOLLOW)
		Does.REEL:
			haste = 12.0
			go = _way * 7.0 * exp(-_t * 5.0)
			if _t > 0.55:
				_back_off(0.6)
		Does.FADE:
			go = _way * 1.2 * exp(-_t * 2.0)
			_apart = minf(_t / 1.1, 1.0)
			if _t > 1.15:
				queue_free()
	if near and does != Does.FADE and does != Does.REEL and does != Does.BACK and not _touched and _wants(p, off):
		_touched = true
		p.hurt(1, global_position)
		Sound.play("shade_hit", global_position)
		_back_off()
	if does != Does.LUNGE and does != Does.FADE:
		go += _apart_from_others() + _from_lamps()
	velocity = velocity.lerp(_round_rocks(go) * (_quick if does != Does.LUNGE else 1.0), minf(1.0, haste * delta))
	velocity.y = 0.0
	move_and_slide()
	_keep_up(delta)
	_turn(toward, far, delta)
	_show(p, delta)


## The traveller's light reached it.
func struck(power: int, from: Vector3) -> void:
	if does == Does.FADE or (does == Does.REEL and _t < 0.1):
		return
	life -= power
	_hurt = 1.0
	_way = _flat(global_position - from).normalized()
	Fx.burst("ink", global_position + Vector3.UP * 0.8)
	if life > 0:
		_do(Does.REEL)
		return
	Sound.play("shade_gone", global_position)
	Fx.burst("light", global_position + Vector3.UP * 0.8)
	Game.gain(Game.LIGHT.shade, global_position + Vector3.UP)
	_open_up()


## The silence round it is over: it goes without a fight and without a reward.
func leave() -> void:
	if does != Does.FADE:
		_way = Vector3.ZERO
		_open_up()


func _open_up() -> void:
	_do(Does.FADE)
	collision_layer = 0
	collision_mask = 0
	Moth.rise(get_parent(), global_position + Vector3.UP * 0.8)
	gone.emit(self)


func _on_pulsed(at: Vector3, reach: float, power: int) -> void:
	var d := global_position - at
	if visible and absf(d.y) < 4.0 and _flat(d).length() < reach + 0.4:
		struck(power, at)


func _do(what: Does) -> void:
	does = what
	_t = 0.0
	if what != Does.FOLLOW and what != Does.GATHER and what != Does.LUNGE:
		_turns.erase(self)


func _back_off(rest := 2.2) -> void:
	_rest = randf_range(rest, rest + 1.2) / _quick
	_do(Does.BACK)


func _give_up() -> void:
	_calm = 3.0
	_to = home
	_do(Does.DRIFT)


## Goes straight for the traveller when it is its turn, else round about, waiting.
func _follow(toward: Vector3, far: float) -> Vector3:
	if _rest < 0.0 and _turns.size() < 2 and not self in _turns and far < CIRCLE + 2.5:
		_turns.append(self)
	if self in _turns or far > CIRCLE + 1.5:
		return toward * SPEED
	var round_about := toward.cross(Vector3.UP) * _side
	return (round_about * 0.55 + toward * clampf(far - CIRCLE, -1.0, 1.0)) * SPEED * 0.8


## Is there someone it can follow: on foot, within its height, not in the light of a lamp?
func _wants(p: Player, off: Vector3) -> bool:
	return p != null and not p.held and p.mode != Player.Mode.RIDE and absf(off.y) < 4.5 and not _safe(p.global_position)


func _safe(at: Vector3) -> bool:
	for l: Lamp in world.lamps.values():
		if l.lit and l.global_position.distance_squared_to(at) < KEPT_OFF * KEPT_OFF:
			return true
	return false


func _lost() -> bool:
	return _flat(global_position - home).length() > LEASH


func _apart_from_others() -> Vector3:
	var out := Vector3.ZERO
	for s in all:
		var d := _flat(global_position - s.global_position)
		var n := d.length()
		if s != self and n < 2.2:
			out += (d / n if n > 0.05 else Vector3(_side, 0, _phase)) * (2.2 - n) * 1.6
	return out


func _from_lamps() -> Vector3:
	var out := Vector3.ZERO
	for l: Lamp in world.lamps.values():
		var d := _flat(global_position - l.global_position)
		var n := d.length()
		if l.lit and n < KEPT_OFF:
			out += d / maxf(n, 0.05) * (KEPT_OFF - n) * 2.0
	return out


## A place to drift to, on the level of its home.
func _somewhere() -> Vector3:
	for i in 6:
		var q := home + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length() * roam
		if absf(world.land.y_at(q.x, q.z) - world.land.y_at(home.x, home.z)) < 3.0:
			return q
	return home


## What would lead up a rock face leads along its foot instead.
func _round_rocks(go: Vector3) -> Vector3:
	var n := go.length()
	if n < 0.05:
		return go
	var l := world.land
	var at := global_position
	var d := go / n * 1.2
	if l.y_at(at.x + d.x, at.z + d.z) - l.y_at(at.x, at.z) < FACE * 1.2:
		return go
	var up := Vector3(l.y_at(at.x + 0.8, at.z) - l.y_at(at.x - 0.8, at.z), 0, l.y_at(at.x, at.z + 0.8) - l.y_at(at.x, at.z - 0.8)).normalized()
	return go - up * maxf(go.dot(up), 0.0)


## Floats a little above whatever is there, land or water.
func _keep_up(delta: float) -> void:
	var at := global_position
	var y := world.land.y_at(at.x, at.z)
	if y < 1.0:
		y = maxf(y, world.water_at(at) + 0.08)
	global_position.y = maxf(lerpf(at.y, y, minf(1.0, delta * 9.0)), y - 0.12)


func _turn(toward: Vector3, far: float, delta: float) -> void:
	var face := velocity if does == Does.DRIFT else toward
	if does == Does.DRIFT and _calm < 0.0 and far < SEES * 1.6:
		face = toward
	if face.length_squared() > 0.02:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), minf(1.0, delta * (2.5 if does == Does.DRIFT else 7.0)))


func _show(p: Player, delta: float) -> void:
	var awake := does != Does.DRIFT
	_blink -= delta
	if _blink < -0.14:
		_blink = randf_range(2.0, 6.0)
	var open := 0.0 if _blink < 0.0 and does != Does.GATHER else (1.0 if awake else 0.55)
	if does == Does.REEL or does == Does.FADE:
		open = 0.25
	_open = move_toward(_open, open, delta * 9.0)
	_alarm = move_toward(_alarm, 1.0 if does in [Does.NOTICE, Does.GATHER, Does.LUNGE] else 0.0, delta * 6.0)
	_gather = move_toward(_gather, 1.0 if does == Does.GATHER else 0.0, delta * (2.4 if does == Does.GATHER else 9.0))
	_hurt = move_toward(_hurt, 0.0, delta * 2.6)
	var inv := global_basis.inverse()
	var gaze := Vector3.ZERO
	if p:
		gaze = inv * (p.global_position + Vector3.UP * 1.2 - global_position - Vector3.UP * 0.85).normalized()
	var rush := 1.0 if does == Does.LUNGE and _t < 0.4 else 0.0
	_look.scale = _look.scale.lerp(Vector3(1.0 + 0.16 * _gather - 0.12 * rush, 1.0 - 0.24 * _gather + 0.02 * sin(_t * 2.0), 1.0 + 0.16 * _gather + 0.3 * rush), minf(1.0, delta * 14.0))
	_look.position.y = 0.88 * _look.scale.y
	_look.set_instance_shader_parameter("i_eyes", Vector4(_open, _alarm, gaze.x, gaze.y))
	_look.set_instance_shader_parameter("i_body", Vector4(_apart, _hurt, _phase, _gather))
	_look.set_instance_shader_parameter("i_flow", (inv * velocity).limit_length(6.0))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
