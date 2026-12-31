class_name Figure
extends Node3D
## A small person, made and moved in code: paper-mask face, dot eyes, robe. The traveller and everyone they meet.
## Stands on its origin and faces -z. Set the fields below every frame and it finds its own steps.
##   figure_build  the mesh for a look      figure_pose  how a body holds itself in each state      scarf, figure_umbrella

signal stepped(left: bool)              ## a foot has landed

## Everything that can be said about how someone looks. Leave out what is ordinary.
const LOOK := {
	robe = 0x2F4550, under = 0xD9CFB8, trim = 0x8A7B5C, skin = 0xF1E8D6, hair = 0x1C1A1A, hat = "",      # hat: "" straw wide hood scarf bun buns cap fur topknot bald
	size = 1.0, girth = 1.0, age = 0.4, scarf = 0, hold = "", pack = "", beard = false,                 # hold: "" lantern staff fan broom brush basket cup; beard: true or its length in metres
	sash = 0x5E4B3C, boots = 0x2A211C, legs = 0x3A3630, hat_col = 0, pack_col = 0x6D7F8C, pouch = 0,     # pack: "" basket umbrella bundle easel. Colours of 0: none, or the usual
	cut = "robe", vest = 0, apron = 0, pattern = "", sleeve = 0.05, braid = false,                      # cut: robe long short; pattern: "" stripe check dots waves, drawn in trim
	eyes = "dot", eye_gap = 0.052, eye_y = -0.024, brows = "", cheeks = 0, freckles = false, wrinkles = false, nose = false,   # eyes: dot wide narrow smile droop; brows: "" soft thick stern worried dots
}

const SHINE := 0.3                   ## how much the lantern in the hand glitters on what is wet

var speed := 0.0                     ## metres per second over the ground: the gait follows it
var climb := 0.0                     ## metres per second upward
var grounded := true
var bowl := 0.0                      ## how steeply the boat rises round whoever sits in it, for the scarf to lie inside
var state := "walk"                  ## walk air glide swim dash fly ride climb sit sleep kneel row
var lean := Vector2.ZERO             ## x turning, y speeding up: -1..1
var gaze := Vector3.INF              ## a point to look at, or INF
var perch := 0.0                     ## height of the seat above the origin for sit, ride and row; 0 is the ground itself
var holds: Array[Vector3] = [Vector3.INF, Vector3.INF]     ## what the left and the right hand hold on to, seen from the origin. INF: nothing
var crawl := Vector2.ZERO            ## for climb: metres per second along the wall, x to the right, y up
var slope := 0.0                     ## how far that wall leans back, in radians; below 0 it hangs over
var bumps := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])       ## how far it stands out under the left hand, the right hand and the feet

var look: Dictionary                 ## what it was made from
var build: FigureBuild
var time := 0.0
var pace := 0.0                      ## speed for a body of size 1, smoothed
var tip := Vector2.ZERO              ## lean, smoothed
var rise := 0.0                      ## climb, smoothed
var phase := 0.0                     ## of the left foot's step
var stroke := 0.0                    ## of swimming and rowing
var hold := 0.0                      ## of the hands' way from hold to hold
var along := Vector2(0, 1)       ## the way they go, smoothed
var dart := 0.0                      ## how much of a leap along the wall it is, 0..1
var lie := 0.0                       ## slope and bumps, smoothed
var knobs := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var sway := 0.0                      ## the foot that carries the weight when standing, -1..1
var old := 0.0                       ## 0 upright, 1 bent with age

static var wind := Vector3(2.0, 0, 0.7)     ## when no world is open

const EASE := {climb = 8.0, walk = 7.0, air = 9.0, glide = 5.0, dash = 14.0, swim = 5.0, fly = 4.0}
const BLINK := 0.16

var _rig: Node3D
var _skel: Skeleton3D
var _body: MeshInstance3D
var _glow: Prop.Glow
var _umbrella: FigureUmbrella
var _held: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _grip := Vector2.ZERO            # how far each hand has got hold of it
var _tails: Array[Scarf] = []
var _weight := {&"walk": 1.0}
var _pose := FigurePose.new()
var _one := FigurePose.new()
var _moved := FigurePose.new()       # what a gesture adds
var _bones: Array[Transform3D] = []
var _gesture := ""
var _gesture_t := 0.0
var _gesture_k := 0.0
var _last_gesture := ""
var _things := {lantern = 1.0, umbrella = 0.0, has_lantern = 1.0, has_umbrella = 1.0}
var _drawn := 0.0                    # the umbrella: 0 on the back, 1 in the hands
var _squash := 0.0
var _squash_v := 0.0
var _was_down := true
var _fall := 0.0
var _look_at := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_in := 1.0
var _blink_in := 2.0
var _sway_to := 0.0
var _sway_in := 0.0
var _mid: PackedVector3Array         # the skirt: two rings of points on springs
var _hem: PackedVector3Array
var _mid_v: PackedVector3Array
var _hem_v: PackedVector3Array
var _swing := Vector3.ZERO           # the lantern hangs here, in the world
var _swing_v := Vector3.ZERO
var _hook := Vector3.ZERO
var _was_at := Vector3.INF
var _late := 0.0
var _skip := 0
var _rng := RandomNumberGenerator.new()


static func traveller() -> Figure:
	return make({robe = 0x4F6A79, under = 0xDDD2BA, skin = 0xF6F1E6, legs = 0x33434D, trim = 0x22343F, sash = 0xB9A47C, pouch = 0x7A5638, scarf = 0xC8321E, hat = "straw", hold = "lantern", pack = "umbrella", age = 0.2})


static func make(look_ := {}) -> Figure:
	if look_.has("beast"):
		return Beast.of(look_)
	var f := Figure.new()
	var l := LOOK.duplicate()
	l.merge(look_, true)
	f._build(l)
	return f


func _build(l: Dictionary) -> void:
	look = l
	old = smoothstep(0.55, 1.0, l.age)
	if old > 0.0 and l.hair == LOOK.hair:
		l.hair = FigureBuild._mix(l.hair, 0xCFCAC0, clampf(old * 1.6, 0.0, 1.0))
	build = FigureBuild.of(l)
	_rng.seed = l.hash()
	time = _rng.randf() * 20.0
	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rig.scale = Vector3.ONE * l.size
	add_child(_rig)
	_skel = Skeleton3D.new()
	_skel.name = "Bones"
	for i in FigureBuild.BONES:
		_skel.add_bone(str(i))
		_skel.set_bone_rest(i, Transform3D(Basis(), build.rest[i]))
	_rig.add_child(_skel)
	_body = MeshInstance3D.new()
	_body.name = "Body"
	_body.mesh = build.mesh
	_body.skin = build.skin
	_skel.add_child(_body)
	_body.skeleton = NodePath("..")
	_bones.resize(FigureBuild.BONES)
	_mid = _ring(FigureBuild.SKIRT + 1)
	_hem = _ring(-1)
	_mid_v.resize(FigureBuild.FOLDS)
	_hem_v.resize(FigureBuild.FOLDS)
	if l.pack == "umbrella":
		_umbrella = FigureUmbrella.new(0xC8321E if l.scarf else 0x7C7357)
		_rig.add_child(_umbrella)
	if l.scarf:
		_tails = [Scarf.new(1.02, 0.118, l.scarf, 0.0, -0.35), Scarf.new(0.80, 0.105, l.scarf, 2.4, 0.55)]
		for s in _tails:
			add_child(s)
	if l.hold == "lantern":
		_glow = Prop.Glow.new()
		_glow.light_color = Color(1.0, 0.70, 0.40)
		_glow.omni_range = 7.5
		_glow.omni_attenuation = 1.3
		_glow.full = 1.5
		_glow.shadow_enabled = false
		_glow.light_specular = SHINE
		_glow.distance_fade_enabled = true
		_glow.distance_fade_begin = 50.0
		_glow.distance_fade_length = 15.0
		_glow.add_to_group("evening")
		_rig.add_child(_glow)
	advance(0.0)


func _ring(first: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in FigureBuild.FOLDS:
		out.append(build.rest[first + i * 2] if first >= 0 else build.body(TAU * i / FigureBuild.FOLDS, build.hem))
	return out


func _ready() -> void:
	if _glow:
		_glow.evening(World.evening)


## A gesture over whatever the body is doing: pulse charge pick wave bow hurt cheer kindle nod point talk
## "charge" is held until the next gesture; "" ends what is going on.
func play(gesture: String) -> void:
	if gesture == "talk" and _gesture == "talk":
		_gesture_t = minf(_gesture_t, 0.4)
		return
	if gesture == "" or not FigurePose.GESTURES.has(gesture):
		_gesture = ""
		return
	_gesture = gesture
	_last_gesture = gesture
	_gesture_t = 0.0


## Lantern lit, umbrella open and so on: "lantern" 0..1, "umbrella" 0..1 (it also opens by itself in the glide),
## and whether they are carried at all: "has_lantern", "has_umbrella".
func show_thing(thing: String, amount: float) -> void:
	if _things.get(thing) == amount:
		return
	_things[thing] = amount
	if thing == "lantern" or thing == "has_lantern":
		var k: float = _things.lantern * _things.has_lantern
		_body.set_instance_shader_parameter("i_lit", k)
		if _glow:
			_glow.lit = k
			_glow.evening(World.evening)


## How much the lantern in the hand glitters on water and wet stone: 1 as usual, 0 when something stands between.
func shine(k: float) -> void:
	if _glow:
		_glow.light_specular = SHINE * k


## Where a hand is ("left", "right"), or the head ("head"), in the world. Also "lantern" and "umbrella" (its crown).
func point(which: String) -> Vector3:
	var p := Vector3(0, 1.0, 0)
	match which:
		"left": p = _bones[FigureBuild.HAND_L] * Vector3(0, -0.04, 0)
		"right": p = _bones[FigureBuild.HAND_R] * Vector3(0, -0.04, 0)
		"head": p = _bones[FigureBuild.HEAD] * (FigureBuild.SKULL - FigureBuild.NECK)
		"lantern": p = _bones[FigureBuild.SWING] * FigureBuild.FLAME
		"umbrella": p = _umbrella.transform * Vector3(0, FigureUmbrella.CROWN, 0) if _umbrella else p
	return _here() * (_rig.transform * p)


func _here() -> Transform3D:
	if not is_inside_tree():
		return transform
	return get_global_transform_interpolated() if is_physics_interpolated_and_enabled() else global_transform


## ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	_late += delta
	_skip -= 1
	if _skip > 0:
		return
	_skip = 1
	var cam := get_viewport().get_camera_3d()
	if cam:
		# far away or behind the camera, a few pictures a second are enough
		var d := cam.global_position.distance_to(global_position)
		_skip = 1 if d < 30.0 else 2 if d < 60.0 else 5 if d < 140.0 else 20
		if d < 140.0 and state in ["ride", "fly", "glide"]:
			_skip = 1      # so fast that the scarf, which hangs in the world, would fall behind and catch up in turn
		if d > 6.0 and cam.is_position_behind(global_position + Vector3.UP):
			_skip = maxi(_skip, 8)
	if not is_visible_in_tree():
		return
	var late := minf(_late, 0.4)
	_late = 0.0
	advance(late)


## Moves the figure on by some seconds. _process calls it; for pictures it can be stepped by hand with set_process(false).
func advance(delta: float) -> void:
	time += delta
	var size: float = look.size
	pace = lerpf(pace, speed / size, 1.0 - exp(-delta * 14.0))
	tip = tip.lerp(lean, 1.0 - exp(-delta * 8.0))
	rise = lerpf(rise, climb, 1.0 - exp(-delta * 12.0))
	_tick_gait(delta)
	_tick_moods(delta)
	_mix(delta)
	_tick_gesture(delta)
	_tick_squash(delta)
	_place(delta)


func _tick_gait(delta: float) -> void:
	if state == "walk" and pace > 0.05:
		var was := phase
		phase += delta / FigurePose.period(pace)
		if grounded and pace > 0.35:
			if floorf(phase) > floorf(was):
				stepped.emit(true)
			if floorf(phase + 0.5) > floorf(was + 0.5):
				stepped.emit(false)
		phase = fposmod(phase, 1.0)
	if state == "climb":
		_tick_holds(delta)
	stroke = fposmod(stroke + delta * (2.5 if state == "row" else lerpf(1.6, 4.4, smoothstep(0.2, 3.0, pace))), TAU)


## From hold to hold: left hand and right foot, then the other two.
func _tick_holds(delta: float) -> void:
	var fast := crawl.length()
	if fast > 0.2:
		along = along.lerp(crawl / fast, 1.0 - exp(-delta * 12.0)).limit_length(1.0)
	var quick := smoothstep(4.0, 7.0, fast)
	dart = lerpf(dart, quick, 1.0 - exp(-delta * (22.0 if quick > dart else 7.0)))
	var was := hold
	hold += delta * minf(fast, 3.2) / FigurePose.span(along)
	if floorf(hold + FigurePose.CAUGHT) > floorf(was + FigurePose.CAUGHT):
		stepped.emit(true)
	if floorf(hold + 0.5 + FigurePose.CAUGHT) > floorf(was + 0.5 + FigurePose.CAUGHT):
		stepped.emit(false)
	lie = lerpf(lie, slope, 1.0 - exp(-delta * 10.0))
	for i in 4:
		knobs[i] = lerpf(knobs[i], bumps[i], 1.0 - exp(-delta * 14.0))


func _tick_moods(delta: float) -> void:
	_sway_in -= delta
	if _sway_in <= 0.0:
		_sway_in = _rng.randf_range(3.5, 8.0)
		_sway_to = _rng.randf_range(0.5, 1.0) * (-1.0 if _sway_to > 0.0 else 1.0)
	sway = lerpf(sway, _sway_to, 1.0 - exp(-delta * 1.8))
	_glance_in -= delta
	if _glance_in <= 0.0:
		_glance_in = _rng.randf_range(1.6, 4.5)
		var still := 1.0 - smoothstep(0.5, 3.0, pace) if state != "climb" else 0.0
		_glance = Vector2(_rng.randf_range(-0.55, 0.55), _rng.randf_range(-0.16, 0.14)) * still * (1.0 if _rng.randf() > 0.35 else 0.0)
	_blink_in -= delta
	if _blink_in < -BLINK:
		_blink_in = _rng.randf_range(1.8, 5.5) if _rng.randf() > 0.15 else 0.10
	# the head turns first, the chest a little after it
	var want := _glance
	if gaze != Vector3.INF:
		var to := (_here() * _rig.transform).affine_inverse() * gaze - FigureBuild.SKULL
		var yaw := atan2(-to.x, -to.z)
		want = Vector2(clampf(yaw, -1.15, 1.15), clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.5))
		if absf(yaw) > 2.3:
			want = Vector2.ZERO
	_look_at = _look_at.lerp(want, 1.0 - exp(-delta * 5.5))


func _mix(delta: float) -> void:
	var now := StringName(state)
	if not _weight.has(now):
		_weight[now] = 0.0
	var rate: float = EASE.get(state, 3.6)
	var sum := 0.0
	for s: StringName in _weight.keys():
		_weight[s] = move_toward(_weight[s], 1.0 if s == now else 0.0, delta * rate)
		if _weight[s] <= 0.0 and s != now:
			_weight.erase(s)
		else:
			sum += smoothstep(0.0, 1.0, _weight[s])
	if sum <= 0.0:
		_weight[now] = 1.0
		sum = 1.0
	_pose.clear()
	for s: StringName in _weight:
		_one.take(s, self)
		_carry(_one, s)
		_pose.add(_one, smoothstep(0.0, 1.0, _weight[s]) / sum)


## The side of the hand that holds something: -1 left, 1 right, 0 none.
func holding() -> int:
	if look.hold == "" or (look.hold == "lantern" and _things.has_lantern < 0.5):
		return 0
	return -1 if look.hold == "lantern" else 1


## How the arm with something in it is held.
func _carry(p: FigurePose, s: StringName) -> void:
	if holding() == 0 or s in [&"glide", &"swim", &"row", &"sleep", &"climb"]:
		return
	var calm := 0.35 if s == &"walk" else 0.55
	if s in [&"fly", &"dash"]:
		if look.hold == "lantern":
			p.hand_l = p.hand_l.lerp(Vector3(-0.27, 1.02, -0.25), 0.8)
		return
	match look.hold:
		"lantern": p.hand_l = Vector3(-0.300, 0.815, -0.095).lerp(p.hand_l + Vector3(-0.07, 0.13, -0.06), calm * 0.4)
		"staff": p.hand_r = Vector3(0.270, 0.80, -0.175) + Vector3(0, 0, (p.hand_r.z + 0.035) * 0.35)
		"broom":
			p.hand_r = Vector3(0.10, 0.82, -0.24)
			p.hand_l = Vector3(-0.04, 0.70, -0.24)
		"fan": p.hand_r = Vector3(0.135, 0.865 + 0.01 * sin(time * 2.4), -0.225)
		"brush": p.hand_r = Vector3(0.150, 0.87, -0.245)
		"cup":
			p.hand_r = Vector3(0.045, 0.835, -0.225)
			p.hand_l = Vector3(-0.030, 0.815, -0.220)
		"basket": p.hand_r = Vector3(0.262, 0.690, -0.075) + Vector3(0, 0, (p.hand_r.z + 0.035) * 0.3)


func _tick_gesture(delta: float) -> void:
	if _gesture != "":
		_gesture_t += delta
		if _gesture_t >= FigurePose.GESTURES[_gesture]:
			_gesture = ""
	var fast := 16.0 if _last_gesture in ["pulse", "hurt"] else 8.0
	var left: float = FigurePose.GESTURES.get(_last_gesture, 1.0) - _gesture_t
	var on := _gesture != "" and left > 0.18
	_gesture_k = move_toward(_gesture_k, 1.0 if on else 0.0, delta * (fast if on else 5.0))
	_one.clear()
	_one.add(_pose, -1.0)
	if _gesture_k > 0.0 and _last_gesture != "":
		var side := holding()
		var lamp := side if side != 0 else 1
		var free := -side if side != 0 else 1
		_pose.gesture(_last_gesture, clampf(_gesture_t / float(FigurePose.GESTURES[_last_gesture]), 0.0, 1.0), smoothstep(0.0, 1.0, _gesture_k), lamp, free, self)
	# what the gesture changes is eased, so one can break into another
	_one.add(_pose, 1.0)
	_pose.add(_one, -1.0)
	var k := 1.0 - exp(-delta * 24.0)
	_moved.add(_moved, -k)
	_moved.add(_one, k)
	_pose.add(_moved, 1.0)


## Landing presses the body together, a jump draws it out.
func _tick_squash(delta: float) -> void:
	var down := grounded and state == "walk"
	if down and not _was_down:
		_squash_v -= clampf(_fall * 0.62, 1.2, 5.5)
	elif not down and _was_down and climb > 1.0:
		_squash_v += 2.4
	_was_down = down
	if not down:
		_fall = maxf(-climb, 0.0)
	var left := delta
	while left > 0.0:
		var h := minf(left, 1.0 / 60.0)
		_squash_v += (-_squash * 260.0 - _squash_v * 20.0) * h
		_squash += _squash_v * h
		left -= h
	_squash = clampf(_squash, -0.30, 0.16)


## ------------------------------------------------------------------ bones

func _place(delta: float) -> void:
	var B := FigureBuild
	var p := _pose
	var here := _here()
	var rig_basis := Basis.from_scale(Vector3(1.0 - _squash * 0.45, 1.0 + _squash * 0.55, 1.0 - _squash * 0.45) * float(look.size))
	_rig.basis = rig_basis
	var world := here * Transform3D(rig_basis, Vector3.ZERO)
	p.hip.y += minf(_squash, 0.0) * 0.55
	var hips := Transform3D(FigurePose.turn(p.tilt), B.HIP + p.hip)
	var chest := hips * Transform3D(FigurePose.turn(p.chest + Vector3(_look_at.y * 0.15, _look_at.x * 0.28, 0)), B.WAIST - B.HIP)
	var nod := p.head + Vector3(_look_at.y * 0.85, _look_at.x * 0.72, -_look_at.x * 0.06) * (1.0 - p.hat)
	var young := lerpf(1.16, 1.0, smoothstep(0.65, 0.95, look.size))
	var head := chest * Transform3D(FigurePose.turn(nod).scaled(Vector3.ONE * young), B.NECK - B.WAIST)
	_bones[B.HIPS] = hips
	_bones[B.CHEST] = chest
	_bones[B.HEAD] = head
	var hat := Transform3D(Basis(), B.SKULL - B.NECK)
	if p.hat > 0.0:
		hat = hat.interpolate_with(Transform3D(FigurePose.turn(Vector3(1.25, 0, 0)), B.SKULL - B.NECK + Vector3(0, 0.02, -0.055)), p.hat)
	_bones[B.HAT] = head * hat
	var shut := maxf(p.hat, 1.0 - absf(clampf(-_blink_in / BLINK, 0.0, 1.0) - 0.5) * 2.0 if _blink_in < 0.0 else 0.0)
	if _gesture == "hurt":
		shut = 1.0
	_bones[B.EYES] = head * Transform3D(Basis.from_scale(Vector3(1.0 + 0.1 * shut, 1.0 - 0.88 * shut, 1.0)), B.SKULL - B.NECK + Vector3(clampf(-_look_at.x, -0.6, 0.6) * 0.012, look.eye_y - _look_at.y * 0.010, -B.HEAD_R.z))
	for i in 2:
		_grip[i] = move_toward(_grip[i], 1.0 if holds[i].is_finite() else 0.0, delta * 2.5)
		if holds[i].is_finite():
			_held[i] = rig_basis.inverse() * holds[i]
	_arm(0, chest, p.hand_l, p.wrist_l)
	_arm(1, chest, p.hand_r, p.wrist_r)
	_leg(0, hips, p.foot_l, p.toe_l, p.knee)
	_leg(1, hips, p.foot_r, p.toe_r, p.knee)
	_things_in_hand(chest, world, delta)
	_skirt(hips, here, delta)
	for i in B.BONES:
		_skel.set_bone_pose(i, _bones[i])
	_ribbons(chest, world, delta)
	_was_at = here.origin


## Two bones from a to b, bending towards the pole. They stretch a little rather than fall short.
func _limb(first: int, a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3, side: float) -> void:
	var d := b - a
	var e := maxf(d.length(), 0.02)
	var k := maxf(1.0, e / ((l1 + l2) * 0.998))
	l1 *= k
	l2 *= k
	var n := d / e
	e = maxf(e, absf(l1 - l2) + 0.001)
	var along := (l1 * l1 - l2 * l2 + e * e) / (2.0 * e)
	var off := sqrt(maxf(l1 * l1 - along * along, 0.0))
	pole -= n * n.dot(pole)
	if pole.length_squared() < 1e-4:
		pole = n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP)       # it would bend along itself
	pole = pole.normalized()
	var mid := a + n * along + pole * off
	var hinge := pole.cross(n) * side          # both bones turn about this one; y.cross(pole) would be nothing for a bone that lies along the pole
	_bones[first] = _bone(a, mid, hinge if along >= 0.0 else -hinge, k)
	_bones[first + 1] = _bone(mid, b, hinge if along <= e else -hinge, k)


func _bone(a: Vector3, b: Vector3, x: Vector3, k: float) -> Transform3D:
	var y := (a - b).normalized()
	x = (x - y * y.dot(x)).normalized()        # exactly at right angles, or the skeleton complains
	return Transform3D(Basis(x, y * k, x.cross(y)), a)


func _arm(s: int, chest: Transform3D, hand: Vector3, wrist: Vector3) -> void:
	var B := FigureBuild
	var side := s * 2 - 1
	var first := B.ARM_L + s * 3
	var a := chest * (build.shoulder(s) - B.WAIST)
	var b := (chest * (hand - B.WAIST)).lerp(_held[s], smoothstep(0.0, 1.0, _grip[s]))
	var reach := (B.UPPER + B.FORE) * 1.18
	if a.distance_to(b) > reach:
		b = a + (b - a).normalized() * reach
	var high := smoothstep(0.95, 1.15, hand.y)
	var pole := chest.basis * Vector3(side * lerpf(0.45, 1.0, high), lerpf(-0.5, -0.4, high), lerpf(1.0, 0.15, high))
	_limb(first, a, b, B.UPPER, B.FORE, pole, 1.0)
	var fore := _bones[first + 1].basis.orthonormalized()
	_bones[first + 2] = Transform3D(fore * FigurePose.turn(wrist), b)


func _leg(s: int, hips: Transform3D, foot: Vector3, toe: Vector3, knee: Vector3) -> void:
	var B := FigureBuild
	var first := B.THIGH_L + s * 3
	var side := s * 2 - 1
	var a := hips * (B.LEG * Vector3(side, 1, 1) - B.HIP)
	_limb(first, a, foot, B.THIGH, B.SHIN, hips.basis * Vector3(knee.x * side, knee.y, knee.z), -1.0)
	_bones[first + 2] = Transform3D(FigurePose.turn(toe), foot)


func _things_in_hand(chest: Transform3D, world: Transform3D, delta: float) -> void:
	var B := FigureBuild
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), chest.origin)
	_bones[B.HOLD] = gone
	_bones[B.SWING] = gone
	var side := holding()
	if side != 0:
		var first := B.HAND_L if side < 0 else B.HAND_R
		var fist := _bones[first] * Vector3(0, -0.036, 0)
		var upright := Basis(Vector3.UP, chest.basis.get_euler().y)
		var walking := sin(phase * TAU) * smoothstep(0.1, 1.5, pace) * float(_weight.get(&"walk", 0.0))
		match look.hold:
			"lantern":
				var up: float = _gesture_k if _last_gesture in ["pulse", "kindle"] else 0.0
				upright *= FigurePose.turn(Vector3(-0.05 - 0.25 * up + 0.05 * walking, 0.80 - 0.60 * up, 0.0))
			"staff": upright *= FigurePose.turn(Vector3(0.03 + 0.16 * walking, 0, -0.03))
			"broom": upright *= FigurePose.turn(Vector3(-0.42, 0.0, 0.18 * sin(time * 1.9) + 0.1))
			"fan": upright *= FigurePose.turn(Vector3(-0.15 + 0.32 * sin(time * 3.6), 0.35, 0.35))
			"brush": upright *= FigurePose.turn(Vector3(0.1, 0.2, -0.15))
			"cup": upright = Basis(upright)
			"basket": upright *= FigurePose.turn(Vector3(0.08 * walking, 0, 0))
		if _weight.has(&"sleep"):
			upright = upright.slerp(upright * FigurePose.turn(Vector3(0, 0, 1.45)), _weight[&"sleep"])
		if look.hold in ["staff", "broom"] and (grounded or _pose.fold > 0.5):
			# long things stand on the ground and slide through the hand
			fist.y = maxf(fist.y, 0.80 * upright.y.y)
		if look.hold == "lantern" and _weight.has(&"climb"):
			# both hands are needed: its stick is put through the belt
			var k := smoothstep(0.0, 1.0, _weight[&"climb"])
			fist = fist.lerp(_bones[B.HIPS] * Vector3(-0.20, 0.17, 0.07), k)
			upright = upright.slerp(_bones[B.HIPS].basis.orthonormalized() * Basis(Vector3.UP, 1.9), k)
		_bones[B.HOLD] = Transform3D(upright, fist)
		_bones[B.SWING] = _hang(world, _bones[B.HOLD] * (B.TIP if look.hold == "lantern" else Vector3(0, 0.0, 0)), upright, delta)
	if _glow:
		_glow.position = _bones[B.SWING] * B.FLAME
	if _umbrella:
		_umbrella.visible = _things.has_umbrella > 0.5
		var want := maxf(_things.umbrella, 1.0 if state == "glide" else 0.0)
		_drawn = move_toward(_drawn, 1.0 if want > 0.0 or _umbrella.open > 0.05 else 0.0, delta * 6.0)
		_umbrella.open = move_toward(_umbrella.open, want if _drawn > 0.7 else 0.0, delta * 4.5)
		var back := chest * Transform3D(Basis(Vector3.BACK, 0.92), Vector3(0.265, 0.665, 0.205) - B.WAIST)
		var hands := chest * (FigurePose.GRIP - B.WAIST)
		var up := Basis.from_euler(Vector3(0.28, 0, 0))
		var over := Transform3D(Basis(chest.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, 0.45)) * up, hands)
		if _weight.has(&"sleep"):
			# laid down beside the sleeper
			back = back.interpolate_with(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.40, 0.040, -0.25)), _weight[&"sleep"])
		_umbrella.transform = back.interpolate_with(over, smoothstep(0.0, 1.0, _drawn))


## A thing on a string: it lags, swings and comes to rest under where it hangs.
func _hang(world: Transform3D, from: Vector3, upright: Basis, delta: float) -> Transform3D:
	var at := world * from
	var far := 0.22 * float(look.size)
	if _swing == Vector3.ZERO or _swing.distance_to(at) > 2.0:
		_swing = at + Vector3.DOWN * far
		_swing_v = Vector3.ZERO
		_hook = at
	var left := minf(delta, 0.1)
	var moved := (at - _hook) / delta if delta > 0.0 else Vector3.ZERO
	_hook = at
	while left > 0.0:
		var h := minf(left, 1.0 / 90.0)
		_swing_v += (Vector3.DOWN * 9.8 + (_air() * 0.3 - _swing_v) * 0.35 + (moved - _swing_v) * 3.0) * h
		var to := _swing + _swing_v * h - at
		to = at + to.normalized() * far
		_swing_v = (to - _swing) / h
		_swing_v = _swing_v.limit_length(9.0)
		_swing = to
		left -= h
	var up := (world.basis.inverse() * (at - _swing)).normalized()
	var x := up.cross(upright.z).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), from)


## The wind here, with its gusts.
func _air() -> Vector3:
	var w := wind
	if World.current and World.current.sky:
		w = Vector3(0.92, 0, 0.38) * float(World.current.sky.now.wind) * 6.0
	var at := _was_at if _was_at != Vector3.INF else Vector3.ZERO
	return w * (0.65 + 0.35 * sin(time * 0.9 + at.x * 0.1) + 0.25 * sin(time * 2.3 + at.z * 0.2))


## Golden threads in the scarf, one for every gift. slowly: a new one is woven in while one looks on.
func weave(n: int, slowly := false) -> void:
	for s in _tails:
		if slowly:
			create_tween().tween_property(s, "threads", float(n), 3.0).set_trans(Tween.TRANS_SINE)
		else:
			s.threads = n


func _ribbons(chest: Transform3D, world: Transform3D, delta: float) -> void:
	if _tails.is_empty() or not is_inside_tree():
		return
	var size: float = look.size
	var body := world * chest
	var right := body.basis.x.normalized()
	# under somebody who sits there is a deck or a back, as long as it does not rear up
	var sits := smoothstep(0.90, 0.97, world.basis.y.normalized().y) if _pose.fold > 0.5 else 0.0
	var floor_y := world.origin.y if grounded else world.origin.y - 40.0 * (1.0 - sits)
	var air := _air()
	for i in 2:
		var s := i * 2 - 1
		var from := FigureBuild.TAILS + Vector3(0.012 + 0.030 * s, -0.012 + 0.010 * i, 0.012)
		var away := (body.basis * Vector3(0.25 * s, -0.45, 1.0)).normalized()
		_tails[i].pull(body * (from - FigureBuild.WAIST), away, right, air, body, size, floor_y, delta, bowl)


## ------------------------------------------------------------------ skirt

## Each column of the skirt hangs on two springs. Legs push it out, wind and speed carry it, the floor holds it up.
func _skirt(hips: Transform3D, here: Transform3D, delta: float) -> void:
	var B := FigureBuild
	var p := _pose
	var size: float = look.size
	var inv := here.basis.orthonormalized().inverse()
	var moved := Vector3.ZERO
	if _was_at != Vector3.INF and delta > 0.0:
		moved = inv * (here.origin - _was_at) / delta / size
	if moved.length_squared() < pace * pace * 0.2:
		moved = Vector3(0, climb / size, -pace)
	var drag := (inv * _air() * 0.5 - moved).limit_length(9.0) * lerpf(0.010, 0.030, p.trail)
	drag.y *= 0.8
	var flat := Basis(Vector3.UP, hips.basis.get_euler().y)
	var stiff := 190.0
	var damp := 17.0
	var h := minf(delta, 1.0 / 30.0)
	var knees := [_bones[B.SHIN_L].origin, _bones[B.SHIN_R].origin]
	var ankles := [_bones[B.FOOT_L].origin, _bones[B.FOOT_R].origin]
	var len2 := build.fold_y() - build.hem
	var ground := grounded or p.fold > 0.5 or p.hat > 0.0
	for i in B.FOLDS:
		var u := flat * B.dir(TAU * i / B.FOLDS)
		var waist := hips * (build.rest[B.SKIRT + i * 2] - B.HIP)
		var mid := hips * (build.rest[B.SKIRT + i * 2 + 1] - B.HIP)
		var hem := hips * (build.body(TAU * i / B.FOLDS, build.hem) - B.HIP)
		if p.trail < 1.0:
			# cloth hangs down even when the body leans
			var hang := waist + flat * (build.rest[B.SKIRT + i * 2 + 1] - build.rest[B.SKIRT + i * 2])
			mid = mid.lerp(hang, 0.45 * (1.0 - p.trail) * (1.0 - p.hat))
			hem = hem.lerp(mid + (hem - mid).lerp(Vector3.DOWN * len2 + u * 0.09, 0.5), 0.7 * (1.0 - p.trail) * (1.0 - p.hat))
		if p.fold > 0.0:
			var front := smoothstep(0.1, 0.8, B.dir(TAU * i / B.FOLDS).dot(Vector3.FORWARD))
			var s := 0 if sin(TAU * i / B.FOLDS) < 0.0 else 1
			var knee_: Vector3 = knees[s] if i % B.FOLDS != 0 else (knees[0] + knees[1]) * 0.5
			var ankle_: Vector3 = ankles[s] if i % B.FOLDS != 0 else (ankles[0] + ankles[1]) * 0.5
			var m2 := (waist + u * 0.13 + Vector3.DOWN * 0.13).lerp(knee_ + u * 0.055 + Vector3(0, 0.055, 0), front)
			var h2 := (m2 + u * 0.10 + Vector3.DOWN * (0.05 if perch < 0.18 else len2 * 0.8)).lerp(ankle_ + u * 0.05 + Vector3(0, 0.10, 0), front)
			mid = mid.lerp(m2, p.fold)
			hem = hem.lerp(h2, p.fold)
		mid += drag * 0.35 * (1.0 - p.fold)
		hem += drag * (1.0 - p.fold)
		_mid_v[i] = _mid_v[i] + ((mid - _mid[i]) * stiff - _mid_v[i] * damp) * h
		_hem_v[i] = _hem_v[i] + ((hem - _hem[i]) * stiff * 0.55 - _hem_v[i] * damp * 0.6) * h
		var m := _mid[i] + _mid_v[i] * h
		var e := _hem[i] + _hem_v[i] * h
		if delta == 0.0:
			m = mid
			e = hem
		if p.fold < 0.9 and hips.basis.y.y > 0.3:
			var heels := maxf(u.dot(flat.z), 0.0)
			for s in 2:
				var thigh := _bones[B.THIGH_L + s * 3].origin
				m = _clear(m, u, thigh, knees[s], hips.origin, 0.12)
				e = _clear(e, u, knees[s], ankles[s], hips.origin, 0.10 + 0.10 * heels)
		if ground:
			m.y = maxf(m.y, 0.030)
			e.y = maxf(e.y, 0.012)
		_mid[i] = m
		_hem[i] = e
		var side := flat * B.dir(TAU * i / B.FOLDS + PI * 0.5)
		_bones[B.SKIRT + i * 2] = _hung(waist, m, side, u, i, 0)
		_bones[B.SKIRT + i * 2 + 1] = _hung(m, e, side, u, i, 1)


## Pushes a point of the skirt out past a leg that would show through it.
func _clear(q: Vector3, u: Vector3, a: Vector3, b: Vector3, centre: Vector3, thick: float) -> Vector3:
	var k := clampf((a.y - q.y) / maxf(a.y - b.y, 0.05), 0.0, 1.0)
	var leg := a.lerp(b, k) - centre
	leg.y = 0.0
	var far := leg.length()
	var facing := leg.dot(u) / maxf(far, 0.001)
	if facing <= 0.0:
		return q
	var need := far * sqrt(facing) + thick * facing
	var have := (q.x - centre.x) * u.x + (q.z - centre.z) * u.z
	return q + u * maxf(need - have, 0.0)


## A skirt bone from a to b, as far as it has turned and stretched from standing.
func _hung(a: Vector3, b: Vector3, side: Vector3, u: Vector3, i: int, part: int) -> Transform3D:
	var B := FigureBuild
	var angle := TAU * i / B.FOLDS
	var ra := build.rest[B.SKIRT + i * 2 + part]
	var rb := build.rest[B.SKIRT + i * 2 + 1] if part == 0 else build.body(angle, build.hem)
	var fold := _frame(b - a, side, u) * _frame(rb - ra, B.dir(angle + PI * 0.5), B.dir(angle)).inverse()
	# a bone can turn and stretch, but not slant. Squared twice: after once, one fold in half a million is still crooked in its last digits, and the
	# skeleton would drop its turn for that one picture
	return Transform3D(fold.orthonormalized().orthonormalized() * Basis.from_scale(fold.get_scale().abs()), a)


func _frame(d: Vector3, side: Vector3, u: Vector3) -> Basis:
	var n := d.normalized()
	var along := absf(n.dot(side))
	if along > 0.9:
		# blown out sideways: the breadth of the cloth turns with it
		var across := n.cross(u) * signf(side.dot(u.cross(Vector3.UP)))
		side = side.lerp(across, smoothstep(0.9, 1.0, along)).normalized()
	var z := side.cross(d).normalized()
	if z.dot(u) < 0.0 and absf(n.dot(u)) < 0.9:
		z = -z
	return Basis(side, d, z)
