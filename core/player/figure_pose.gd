class_name FigurePose
extends RefCounted
## How a body holds itself. One set of numbers per state, worked out from time and speed, then mixed by weight.
## Places are in the figure's own space at size 1: standing, -z ahead, x to its right. Hands are given as if the chest stood
## upright and are carried along by it; feet stay where they are put. Turns are (forwards, to the left, tilting left).

const HIP := FigureBuild.HIP
const WATER := 0.9                      ## where the surface is on a swimmer

var hip := Vector3.ZERO                 ## moved from where it is when standing
var tilt := Vector3.ZERO
var chest := Vector3.ZERO
var head := Vector3.ZERO
var hand_l := Vector3.ZERO
var hand_r := Vector3.ZERO
var wrist_l := Vector3.ZERO
var wrist_r := Vector3.ZERO
var foot_l := Vector3.ZERO              ## the ankle
var foot_r := Vector3.ZERO
var toe_l := Vector3.ZERO
var toe_r := Vector3.ZERO
var knee := Vector3(0, 0, -1)           ## the way the knees point; x spreads them
var fold := 0.0                         ## how far the skirt is sat upon
var trail := 0.0                        ## how freely the skirt streams behind
var hat := 0.0                          ## 1: tipped over the face


static func turn(e: Vector3) -> Basis:
	return Basis.from_euler(Vector3(-e.x, e.y, e.z))


func clear() -> void:
	hip = Vector3.ZERO
	tilt = Vector3.ZERO
	chest = Vector3.ZERO
	head = Vector3.ZERO
	hand_l = Vector3.ZERO
	hand_r = Vector3.ZERO
	wrist_l = Vector3.ZERO
	wrist_r = Vector3.ZERO
	foot_l = Vector3.ZERO
	foot_r = Vector3.ZERO
	toe_l = Vector3.ZERO
	toe_r = Vector3.ZERO
	knee = Vector3.ZERO
	fold = 0.0
	trail = 0.0
	hat = 0.0


func add(p: FigurePose, w: float) -> void:
	hip += p.hip * w
	tilt += p.tilt * w
	chest += p.chest * w
	head += p.head * w
	hand_l += p.hand_l * w
	hand_r += p.hand_r * w
	wrist_l += p.wrist_l * w
	wrist_r += p.wrist_r * w
	foot_l += p.foot_l * w
	foot_r += p.foot_r * w
	toe_l += p.toe_l * w
	toe_r += p.toe_r * w
	knee += p.knee * w
	fold += p.fold * w
	trail += p.trail * w
	hat += p.hat * w


## A place that moves with the hips, given as if standing.
func with_hips(p: Vector3) -> Vector3:
	return HIP + hip + turn(tilt) * (p - HIP)


func _legs(l: Vector3, r: Vector3, toes: float) -> void:
	foot_l = with_hips(l)
	foot_r = with_hips(r)
	toe_l = Vector3(tilt.x + toes, tilt.y, tilt.z)
	toe_r = toe_l


func _rest_arms() -> void:
	hand_l = Vector3(-0.222, 0.652, -0.035)
	hand_r = Vector3(0.222, 0.652, -0.035)
	wrist_l = Vector3.ZERO
	wrist_r = Vector3.ZERO


## Fills in the pose of a state.
func take(state: StringName, f: Figure) -> void:
	clear()
	knee = Vector3(0.12, 0, -1)
	_rest_arms()
	match state:
		&"walk": _walk(f)
		&"air": _air(f)
		&"glide": _glide(f)
		&"swim": _swim(f)
		&"dash": _dash(f)
		&"fly": _fly(f)
		&"ride": _ride(f)
		&"sit": _sit(f)
		&"sleep": _sleep(f)
		&"kneel": _kneel(f)
		&"row": _row(f)
		&"climb": _climb(f)


## ------------------------------------------------------------------ on foot

## Length of the ground covered by a foot while it stands, at a speed (both at size 1).
static func stance(v: float) -> float:
	return 0.50 * (1.0 - exp(-v * 1.25)) + 0.042 * v


## The part of a step cycle a foot is on the ground.
static func duty(v: float) -> float:
	return lerpf(0.64, 0.27, smoothstep(0.8, 5.6, v))


## Seconds from one left step to the next.
static func period(v: float) -> float:
	return stance(v) / maxf(v * duty(v), 0.01)


func _walk(f: Figure) -> void:
	var v := f.pace
	var go := smoothstep(0.05, 0.9, v)
	var run := smoothstep(2.2, 6.0, v)
	var old := f.old
	var t := f.time
	var ph := f.phase
	var idle := 1.0 - go
	# standing: breath, weight wandering from foot to foot
	var breath := sin(t * lerpf(1.7, 1.3, old))
	var shift := f.sway * idle
	var d := duty(v)
	var e := stance(v)
	foot_l = _foot(fposmod(ph, 1.0), d, e, v, run, -1.0)
	toe_l = _toe
	foot_r = _foot(fposmod(ph + 0.5, 1.0), d, e, v, run, 1.0)
	toe_r = _toe
	foot_l = foot_l.lerp(Vector3(-0.092, 0.08, 0.012), idle)
	foot_r = foot_r.lerp(Vector3(0.092, 0.08, -0.022), idle)
	toe_l = toe_l.lerp(Vector3(0, 0.22, 0), idle)
	toe_r = toe_r.lerp(Vector3(0, -0.22, 0), idle)
	# the body is highest over a standing leg when walking, and in the air between two steps when running
	var beat := cos(TAU * 2.0 * (ph - d * 0.5))
	var bob := beat * lerpf(0.016 * go, -0.034, run)
	hip = Vector3(shift * 0.022, -0.026 - 0.010 * go - 0.030 * run + bob - 0.010 * old, 0.0)
	var side := cos(TAU * (ph - d * 0.5))        # 1 over the left foot
	hip.x -= side * 0.020 * go * (1.0 - 0.5 * run)
	var speed_lean := lerpf(0.04, 0.33, run) * go
	tilt = Vector3(speed_lean * 0.55 + f.tip.y * 0.10, side * 0.0, -f.tip.x * 0.15 * go - shift * 0.035)
	var twist := sin(TAU * (ph - d * 0.5)) * go
	tilt.y = -twist * lerpf(0.10, 0.17, run)
	tilt.z += side * 0.035 * go
	var stoop := old * 0.30
	chest = Vector3(speed_lean * 0.6 + stoop + breath * 0.012 * idle, twist * lerpf(0.20, 0.36, run), -tilt.z * 0.8 + shift * 0.02)
	head = Vector3(-speed_lean * 0.8 - stoop * 0.85 + bob * 0.8, -tilt.y - chest.y, -shift * 0.03 + side * 0.012 * go)
	# arms swing against the legs, bent when running
	var sw := sin(TAU * (ph - d * 0.5)) * lerpf(0.13, 0.20, run) * go
	var up := 0.12 * run
	var out := 0.03 * run + 0.012 * go
	hand_l += Vector3(-out - breath * 0.002, up + absf(sw) * 0.18 + maxf(sw, 0.0) * 0.30 * run + breath * 0.004 * idle, -sw - 0.06 * run)
	hand_r += Vector3(out + breath * 0.002, up + absf(sw) * 0.18 + maxf(-sw, 0.0) * 0.30 * run + breath * 0.004 * idle, sw - 0.06 * run)
	trail = run * 0.5


var _toe := Vector3.ZERO

## Where an ankle is at phase p of its step: down until `d`, then swinging through. Heel first, off the toes.
func _foot(p: float, d: float, e: float, v: float, run: float, s: float) -> Vector3:
	var x := lerpf(0.088, 0.055, smoothstep(0.5, 5.0, v)) * s
	var pitch := 0.0
	var z := 0.0
	var y := 0.0
	if p < d:
		var u := p / d
		z = lerpf(-e * 0.5, e * 0.5, u)
		pitch = lerpf(-0.32 * (1.0 - run * 0.6), 0.0, smoothstep(0.0, 0.18, u)) + 0.75 * smoothstep(0.55, 1.0, u)
	else:
		var u := (p - d) / (1.0 - d)
		# leaves and meets the ground at the speed of the ground
		var m := e * (1.0 - d) / d
		z = _hermite(e * 0.5, -e * 0.5, m, m, u)
		y = sin(PI * pow(u, 0.80)) * lerpf(0.045, 0.21, run) * smoothstep(0.0, 1.0, v)
		pitch = lerpf(0.75 + 0.65 * run * sin(PI * minf(u * 1.5, 1.0)), -0.32 * (1.0 - run * 0.6), smoothstep(0.1, 0.92, u))
	pitch *= smoothstep(0.1, 1.2, v)
	_toe = Vector3(pitch, 0.06 * s * -1.0, 0)
	# roll over the ball of the foot, or the heel
	var pivot := Vector3(0, -0.08, -0.095 if pitch > 0.0 else 0.045)
	var a := pivot + turn(Vector3(pitch, 0, 0)) * -pivot
	return Vector3(x, 0.08 + y, z) + a


static func _hermite(a: float, b: float, ma: float, mb: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * a + (u3 - 2.0 * u2 + u) * ma + (-2.0 * u3 + 3.0 * u2) * b + (u3 - u2) * mb


## ------------------------------------------------------------------ off the ground

func _air(f: Figure) -> void:
	var k := clampf(f.rise / 5.0, -1.0, 1.0)
	var up := maxf(k, 0.0)
	var down := maxf(-k, 0.0)
	var t := f.time
	var fwd := smoothstep(0.5, 6.0, f.pace)
	tilt = Vector3(0.10 + 0.14 * fwd * up - 0.06 * down, 0, -f.tip.x * 0.14)
	hip = Vector3(0, 0.0, 0)
	chest = Vector3(0.02 + 0.10 * fwd - 0.10 * up, 0, 0)
	head = Vector3(-0.10 - 0.12 * up + 0.28 * down, 0, 0)
	_legs(Vector3(-0.075, 0.13 + 0.15 * up + 0.04 * down, -0.15 * (up * 0.8 + 0.35) - 0.06 * down),
		Vector3(0.075, 0.12 + 0.04 * up, 0.15 * (0.4 + fwd) * (1.0 - 0.7 * down)), 0.35 + 0.35 * up - 0.3 * down)
	toe_r.x += 0.35 * (1.0 - down)
	var flap := sin(t * 9.0) * 0.02 * down
	hand_l = Vector3(-0.30 - 0.05 * down, 0.80 + 0.10 * up + 0.20 * down + flap, -0.10 + 0.08 * up)
	hand_r = Vector3(0.30 + 0.05 * down, 0.80 + 0.10 * up + 0.20 * down - flap, -0.10 + 0.08 * up)
	trail = 0.35


func _glide(f: Figure) -> void:
	var t := f.time
	var sway := sin(t * 1.7) * 0.05 + sin(t * 2.9 + 1.0) * 0.02
	tilt = Vector3(0.20 + 0.06 * sin(t * 1.3) + f.tip.y * 0.16, 0, -f.tip.x * 0.34 + sway)
	# the hips swing out under the hands
	hip = Vector3(-f.tip.x * 0.10 + sway * 0.5, 0.0, 0.03 + 0.02 * sin(t * 1.3))
	chest = Vector3(-0.12, 0, f.tip.x * 0.16 - sway * 0.6)
	head = Vector3(-0.12, -f.tip.x * 0.22, f.tip.x * 0.10)
	var kick := sin(t * 2.3) * 0.030
	_legs(Vector3(-0.065, 0.115 + 0.01 * sin(t * 1.9), 0.13 + kick), Vector3(0.062, 0.150, 0.20 - kick), 0.75)
	toe_r.x += 0.15
	hand_l = GRIP + Vector3(-0.012, -0.030, 0.012)
	hand_r = GRIP + Vector3(0.012, 0.040, 0.010)
	wrist_l = Vector3(0.5, 0, 0)
	wrist_r = Vector3(0.5, 0, 0)
	trail = 0.8


const GRIP := Vector3(0.0, 1.10, -0.355)     ## where the umbrella is held, in chest space


func _dash(f: Figure) -> void:
	var t := f.time
	tilt = Vector3(0.78, 0, -f.tip.x * 0.2)
	hip = Vector3(0, -0.04, 0.05)
	chest = Vector3(0.18, 0, 0)
	head = Vector3(-0.72, 0, 0)
	_legs(Vector3(-0.07, 0.26, -0.20), Vector3(0.07, 0.13, 0.12), 0.35)
	toe_r.x += 0.6
	hand_l = Vector3(-0.28, 0.78 + 0.01 * sin(t * 30.0), 0.22)
	hand_r = Vector3(0.28, 0.78 - 0.01 * sin(t * 30.0), 0.22)
	trail = 1.0


func _fly(f: Figure) -> void:
	var t := f.time
	var go := smoothstep(0.5, 7.0, f.pace)
	var wave := sin(t * 1.6)
	tilt = Vector3(lerpf(0.10, 1.12, go) - clampf(f.rise * 0.05, -0.4, 0.5) * go, 0, -f.tip.x * 0.55)
	hip = Vector3(0, 0.10 + wave * 0.03, 0.18 * go)
	chest = Vector3(-0.10 * go, 0, 0)
	head = Vector3(-0.92 * go, -f.tip.x * 0.25, 0)
	var k := sin(t * 2.4) * 0.03
	_legs(Vector3(-0.06, 0.12 + 0.05 * (1.0 - go), 0.05 + k), Vector3(0.06, 0.15, 0.09 - k), 0.8)
	hand_l = Vector3(-0.36, lerpf(0.82, 0.90, go) + 0.03 * wave, lerpf(-0.06, 0.10, go))
	hand_r = Vector3(0.36, lerpf(0.82, 0.90, go) + 0.03 * wave, lerpf(-0.06, 0.10, go))
	trail = lerpf(0.5, 1.0, go)


func _swim(f: Figure) -> void:
	var t := f.time
	var go := smoothstep(0.2, 3.0, f.pace)
	var c := f.stroke
	tilt = Vector3(lerpf(0.12, 1.02, go), 0, -f.tip.x * 0.2)
	var bob := sin(t * 1.8) * 0.018 + 0.02 * go * sin(c - 0.8)
	hip = Vector3(0, WATER + 0.035 - 0.485 * cos(tilt.x) - HIP.y + bob, 0.30 * go)
	chest = Vector3(-0.10 * go, 0, 0)
	head = Vector3(-tilt.x * 0.84 - 0.03, 0, 0)
	# reach, sweep, gather
	var out := 0.5 - 0.5 * cos(c)
	var ahead := 0.5 + 0.5 * cos(c)
	var y := lerpf(0.86, 1.22 * ahead + 0.90 * (1.0 - ahead), go)
	hand_r = Vector3(lerpf(0.30 + 0.05 * sin(t * 2.6), 0.07 + 0.27 * out, go), lerpf(0.84 + 0.03 * cos(t * 2.6), y, go), lerpf(-0.17, -0.16, go))
	hand_l = hand_r * Vector3(-1, 1, 1)
	var draw := maxf(sin(c), 0.0)
	var kick := sin(t * 5.0) * 0.05 * (1.0 - go)
	_legs(Vector3(-0.08 - 0.10 * draw * go, 0.14 + 0.16 * draw * go, 0.02 + kick), Vector3(0.08 + 0.10 * draw * go, 0.14 + 0.16 * draw * go, 0.02 - kick), 0.7)
	knee = Vector3(0.12 + 0.7 * draw * go, 0, -1)
	trail = 0.7


## ------------------------------------------------------------------ on a wall

const CHEST_ON_WALL := 0.62              ## height above the feet of the middle all this is measured from
const HOLDS: Array[Vector2] = [Vector2(-0.27, 0.57), Vector2(0.27, 0.57), Vector2(-0.19, -0.30), Vector2(0.19, -0.30)]     ## left hand, right hand, feet: on the wall, from there
const REACH := Vector2(0.11, 0.17)       ## how far each goes ahead of that place and stays behind it
const STAYS := 0.56                      ## the part of the time a hand holds on
const CAUGHT := 0.0                      ## when in its round a hand takes hold


## Metres along the wall in one round of the hands.
static func span(way: Vector2) -> float:
	return 2.0 * (REACH * way).length() / STAYS + 0.05


func _climb(f: Figure) -> void:
	var s := clampf(f.lie, -0.45, 0.85)
	var out := Vector3(0, sin(s), cos(s))
	var up := Vector3(0, cos(s), -sin(s))
	# the wall is where the round body leans on it, see Player: with its feet's end or, under an overhang, with its head's
	var mid := Vector3(0, 0.28 if s > 0.0 else 1.22, 0) - out * 0.28
	mid += up * (Vector3(0, CHEST_ON_WALL, 0) - mid).dot(up)
	var at: Array[Vector3] = []
	var ahead: Array[float] = []
	for i in 4:
		var u := fposmod(f.hold + (0.0 if i in [0, 3] else 0.5), 1.0)
		var a := lerpf(1.0, -1.0, u / STAYS)
		var lift := 0.0
		if u > STAYS:
			var k := (u - STAYS) / (1.0 - STAYS)
			a = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, k))
			lift = sin(PI * k)
		var q := HOLDS[i] + REACH * f.along * a
		# a leap along the wall: the legs push off, both hands reach
		q = q.lerp(HOLDS[i] + f.along * (Vector2(0.10, 0.20) if i < 2 else Vector2(-0.10, -0.12)), f.dart)
		ahead.append(a)
		at.append(mid + Vector3(q.x, 0, 0) + up * q.y + out * (f.knobs[i] + lift * 0.08 * (1.0 - f.dart) + (0.03 if i < 2 else 0.10)))
	var pull := (ahead[0] - ahead[1]) * 0.5 * (1.0 - f.dart)       # 1 when the left hand is ahead
	var breath := sin(f.time * 1.9)
	hip = mid + out * 0.235 - HIP + Vector3(f.along.x * 0.02 * pull, 0.012 * absf(pull), 0)
	tilt = Vector3(s - 0.05, 0, pull * 0.05 * f.along.y)
	chest = Vector3(0.10 + breath * 0.012, -pull * 0.12 * f.along.y, -pull * 0.07 * f.along.y)
	head = Vector3(-0.42 * maxf(f.along.y, 0.0) + 0.22 * maxf(-f.along.y, 0.0) - 0.05, -f.along.x * 0.75, 0)
	hand_l = _on_chest(at[0])
	hand_r = _on_chest(at[1])
	foot_l = at[2]
	foot_r = at[3]
	toe_l = Vector3(s - 0.55, 0.35, 0)
	toe_r = Vector3(s - 0.55, -0.35, 0)
	knee = Vector3(0.95, 0.35, -0.5)
	trail = 0.1


## A place in the figure's space as the arms take it: as if the chest stood upright.
func _on_chest(p: Vector3) -> Vector3:
	var c := Transform3D(turn(tilt), HIP + hip) * Transform3D(turn(chest), FigureBuild.WAIST - HIP)
	return FigureBuild.WAIST + c.affine_inverse() * p


## ------------------------------------------------------------------ at rest

func _down(f: Figure, height: float) -> void:
	hip = Vector3(0, height + 0.105 - HIP.y, 0.0)
	fold = 1.0
	if height > 0.18:
		foot_l = Vector3(-0.085, 0.08, -0.25)
		foot_r = Vector3(0.085, 0.08, -0.23)
	else:
		foot_l = Vector3(-0.092, 0.08, -0.335)
		foot_r = Vector3(0.092, 0.08, -0.310)
	toe_l = Vector3(0, 0.12, 0)
	toe_r = Vector3(0, -0.12, 0)
	knee = Vector3(0.16, 0.6, -1)
	var breath := sin(f.time * lerpf(1.6, 1.2, f.old))
	chest = Vector3(0.05 + f.old * 0.22 + breath * 0.012, 0, 0)
	head = Vector3(-0.03 - f.old * 0.18, 0, 0)


func _sit(f: Figure) -> void:
	_down(f, f.perch)
	hand_l = Vector3(-0.095, 0.755, -0.200)
	hand_r = Vector3(0.095, 0.750, -0.205)
	wrist_l = Vector3(0.3, 0, 0)
	wrist_r = Vector3(0.3, 0, 0)
	chest.z = f.sway * 0.03


func _ride(f: Figure) -> void:
	_down(f, f.perch)
	var t := f.time
	var fast := smoothstep(1.0, 14.0, f.speed)
	chest += Vector3(0.10 + 0.24 * fast - clampf(f.rise * 0.02, -0.2, 0.25), 0, -f.tip.x * 0.16 + sin(t * 1.1) * 0.02)
	head += Vector3(-0.10 - 0.18 * fast, 0, f.tip.x * 0.08)
	hand_l = Vector3(-0.115, 0.69, -0.215)
	hand_r = Vector3(0.115, 0.69, -0.215)
	hip.y += sin(t * 2.2) * 0.004


func _row(f: Figure) -> void:
	_down(f, f.perch)
	var c := f.stroke
	var pull := sin(c)
	chest.x += 0.12 + 0.26 * cos(c)
	head.x -= 0.10 + 0.20 * cos(c)
	hand_l = Vector3(-0.13, 0.80 + 0.045 * pull, -0.23 - 0.055 * cos(c))
	hand_r = Vector3(0.13, 0.80 + 0.045 * pull, -0.23 - 0.055 * cos(c))


func _kneel(f: Figure) -> void:
	var breath := sin(f.time * 1.5)
	hip = Vector3(0, 0.185 - HIP.y, 0.03)
	foot_l = Vector3(-0.060, 0.055, 0.165)
	foot_r = Vector3(0.060, 0.055, 0.165)
	toe_l = Vector3(1.45, 0, 0)
	toe_r = Vector3(1.45, 0, 0)
	knee = Vector3(0.15, -0.25, -1)
	fold = 0.55
	chest = Vector3(0.04 + f.old * 0.22 + breath * 0.012, 0, 0)
	head = Vector3(0.02 - f.old * 0.16, 0, 0)
	hand_l = Vector3(-0.085, 0.625, -0.165)
	hand_r = Vector3(0.085, 0.625, -0.165)
	wrist_l = Vector3(0.4, 0, 0)
	wrist_r = Vector3(0.4, 0, 0)


## On the back, hat over the eyes.
func _sleep(f: Figure) -> void:
	var breath := sin(f.time * 0.9)
	tilt = Vector3(-1.50, 0, 0)
	hip = Vector3(0, 0.150 - HIP.y, -0.12)
	chest = Vector3(0.10 + breath * 0.02, 0, 0)
	head = Vector3(0.10, 0.12, 0)
	_legs(Vector3(-0.085, 0.13, 0.01), Vector3(0.075, 0.10, -0.01), 0.35)
	toe_l.y = 0.25
	toe_r.y = -0.3
	knee = Vector3(0.3, 0, -1)
	hand_l = Vector3(-0.045, 0.845 + breath * 0.004, -0.185 - breath * 0.006)
	hand_r = Vector3(0.050, 0.800 + breath * 0.004, -0.180 - breath * 0.006)
	hat = 1.0


## ------------------------------------------------------------------ gestures

## Seconds a gesture lasts. "charge" is held until the next one.
const GESTURES := {pulse = 0.6, charge = 6.0, pick = 1.0, wave = 1.9, bow = 1.9, hurt = 0.55, cheer = 1.7, kindle = 1.8, nod = 0.9, point = 1.9, talk = 2.2}


func _hand(s: int) -> Vector3:
	return hand_l if s < 0 else hand_r


func _to_hand(s: int, to: Vector3, k: float, wrist := Vector3.ZERO) -> void:
	to.x *= s
	if s < 0:
		hand_l = hand_l.lerp(to, k)
		wrist_l = wrist_l.lerp(wrist * Vector3(1, -1, -1), k)
	else:
		hand_r = hand_r.lerp(to, k)
		wrist_r = wrist_r.lerp(wrist, k)


## Lays a gesture over the pose: u runs 0..1, k is how strongly. lamp: the side of the hand that holds something, free: the other.
func gesture(g: String, u: float, k: float, lamp: int, free: int, f: Figure) -> void:
	var t := f.time
	match g:
		"pulse":
			var out := smoothstep(0.0, 0.22, u) * smoothstep(1.0, 0.45, u)
			_to_hand(lamp, Vector3(0.14, 1.20, -0.30), k)
			_to_hand(free, Vector3(0.33, 0.82, 0.12), k * 0.8)
			chest += Vector3(0.16 - 0.34 * out, 0.10 * lamp, 0) * k
			head.x -= 0.14 * out * k
			hip.y += 0.018 * out * k
		"charge":
			var grow := smoothstep(0.0, 0.12, u)
			var shake := Vector3(sin(t * 47.0), sin(t * 53.0), 0) * 0.003 * grow
			_to_hand(lamp, Vector3(0.075, 0.90, -0.22) + shake, k)
			_to_hand(free, Vector3(0.03, 0.86, -0.25) + shake, k * 0.9)
			chest.x += 0.16 * k
			head.x += 0.10 * k
			hip.y -= 0.045 * k * grow
		"pick":
			var down := smoothstep(0.0, 0.42, u) * smoothstep(1.0, 0.55, u)
			hip += Vector3(0, -0.20, 0.05) * down
			tilt.x += 0.42 * down
			chest.x += 0.60 * down
			head.x -= 0.35 * down
			_to_hand(free, Vector3(0.10, 0.73, -0.33), k * maxf(down, 0.2))
		"wave":
			_to_hand(free, Vector3(0.405 + 0.045 * sin(t * 11.0), 1.15, -0.10), k, Vector3(0.2, 0, -0.35 * sin(t * 11.0 - 0.6)))
			chest.z += 0.05 * free * k
			head.z -= 0.07 * free * k
		"bow":
			var down := smoothstep(0.0, 0.35, u) * smoothstep(1.0, 0.66, u)
			tilt.x += 0.22 * down
			hip.z += 0.05 * down
			chest.x += 0.55 * down
			head.x += 0.24 * down
			_to_hand(free, Vector3(0.05, 0.76, -0.20), k * 0.9)
			if lamp != 0 and f.look.hold in ["", "cup"]:
				_to_hand(-free, Vector3(0.05, 0.76, -0.20), k * 0.9)
		"hurt":
			var hit := smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.2, u)
			chest.x -= 0.42 * hit
			chest.y += 0.25 * hit
			head.x += 0.35 * hit
			hip += Vector3(0, -0.03, 0.07) * hit
			_to_hand(free, Vector3(0.36, 1.0, -0.12), hit)
			_to_hand(-free, Vector3(0.36, 0.95, -0.05), hit * 0.8)
		"cheer":
			var hop := absf(sin(u * PI * 3.0)) * k
			_to_hand(free, Vector3(0.40, 1.20 + 0.03 * hop, -0.06), k)
			_to_hand(-free, Vector3(0.40, 1.16 + 0.03 * hop, -0.08), k)
			chest.x -= 0.12 * k
			head.x -= 0.16 * k
			if f.state == "walk" and f.pace < 0.5:
				hip.y += 0.085 * hop
				foot_l.y += 0.085 * hop
				foot_r.y += 0.085 * hop
				toe_l.x += 0.5 * hop
				toe_r.x += 0.5 * hop
		"kindle":
			var reach := smoothstep(0.0, 0.4, u) * smoothstep(1.0, 0.7, u)
			_to_hand(lamp, Vector3(0.10, 1.08, -0.33), k)
			_to_hand(free, Vector3(0.13, 0.98, -0.28), k * 0.7)
			chest += Vector3(0.12 * reach, 0.10 * lamp, 0)
			head.x -= 0.12 * reach
		"nod":
			head.x += (0.26 * sin(u * TAU * 2.0 - 0.6) + 0.10) * k
			chest.x += 0.03 * k
		"point":
			_to_hand(free, Vector3(0.10, 1.03, -0.36), k)
			chest.y += 0.16 * free * k
			head.y -= 0.10 * free * k
		"talk":
			var a := t * 3.1
			_to_hand(free, Vector3(0.17 + 0.05 * sin(a), 0.86 + 0.045 * sin(a * 1.6 + 1.0), -0.23 + 0.02 * cos(a)), k * 0.95, Vector3(0.2 * sin(a), 0, 0.3 * sin(a * 0.8)))
			head += Vector3(0.06 * sin(a * 1.5), 0.07 * sin(a * 0.7), 0.05 * sin(a * 0.9 + 1.0)) * k
			chest += Vector3(0.03, 0.04 * sin(a * 0.7), 0) * k
