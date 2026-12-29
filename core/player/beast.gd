class_name Beast
extends Figure
## An animal where a person might stand: a puppet of two or three props. Folk get one when their look names it:
##   folk("laotuo", {beast = "camel_lying", size = 1.4}, at, yaw)
## <beast> is the body. Its mark "neck" carries the prop <beast>_head (origin in the joint, looking to -z, mark "eyes" between the
## eyes) and its mark "tail" the prop <beast>_tail (origin at the root, hanging or pointing to +z), when there are such props.
## It breathes, looks at whoever comes, nods as it talks, rocks as it walks. become("buffalo_up") gives it another pose.
## size is only how high the mark above it floats and how it breathes; the props are drawn as large as they are.

const LASTS := {nod = 0.9, talk = 1.2, bow = 1.9, wave = 1.5, cheer = 1.1, pick = 1.4, point = 1.8, hurt = 0.5, pulse = 0.6}

var beast := ""

var _trunk: Prop
var _hull: StaticBody3D              ## what one bumps into: it stands still while the animal breathes, a body may not be stretched
var _neck: Node3D
var _skull: Prop
var _tail: Node3D
var _head_at := Vector2.ZERO         ## x yaw, y pitch of the head, eased
var _hop := 0.0


static func of(look_: Dictionary) -> Beast:
	var b := Beast.new()
	b.look = LOOK.duplicate()
	b.look.merge(look_, true)
	b._rig = Node3D.new()
	b._rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it breathes and rocks in _process
	b.add_child(b._rig)
	b._rng.randomize()
	b.time = b._rng.randf() * 20.0
	b._wear(look_.beast)
	return b


## Another pose of the same animal, taken with a heave.
func become(pose: String) -> void:
	if pose == beast:
		return
	var t := create_tween()
	t.tween_property(self, "_hop", 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_wear.bind(pose))
	t.tween_property(self, "_hop", 0.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t.finished


func _wear(pose: String) -> void:
	beast = pose
	for n: Node3D in [_trunk, _hull, _neck, _tail]:
		if n:
			n.queue_free()
	_neck = null
	_tail = null
	_skull = null
	_trunk = Prop.make(pose)
	_hull = _trunk.body
	if _hull:
		_trunk.remove_child(_hull)
		add_child(_hull)
	_rig.add_child(_trunk)
	var kin := pose.get_slice("_", 0)
	for part: String in ["head", "tail"]:
		var own := "%s_%s" % [pose, part]
		if not PropData.exists(own):
			own = "%s_%s" % [kin, part]
		var mark: String = "neck" if part == "head" else "tail"
		if not PropData.exists(own) or not _trunk.has_mark(mark):
			continue
		var joint := Node3D.new()
		joint.transform = _trunk.data.marks[mark]
		_rig.add_child(joint)
		var p := Prop.make(own, false)
		joint.add_child(p)
		if part == "head":
			_neck = joint
			_skull = p
		else:
			_tail = joint


func _ready() -> void:
	pass


func play(gesture: String) -> void:
	if not LASTS.has(gesture):
		return
	if gesture == "talk" and _gesture == "talk":
		return
	_gesture = gesture
	_gesture_t = 0.0


func show_thing(_thing: String, _amount: float) -> void:
	pass


func point(which: String) -> Vector3:
	if which == "head" and _skull:
		return (_skull.at("eyes") if _skull.has_mark("eyes") else _neck.global_transform * Transform3D(Basis(), Vector3(0, 0.2, -0.3))).origin
	return _here() * Vector3(0, 1.1 * float(look.size), -0.4)


func advance(delta: float) -> void:
	time += delta
	pace = lerpf(pace, speed, 1.0 - exp(-delta * 6.0))
	_glance_in -= delta
	if _glance_in <= 0.0:
		_glance_in = _rng.randf_range(2.0, 6.0)
		_glance = Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.15, 0.2)) if _rng.randf() > 0.4 else Vector2.ZERO
	var want := _glance
	if state == "sleep":
		want = Vector2(0, 0.45)
	elif gaze != Vector3.INF and _neck:
		var to := (_here() * _rig.transform * _neck.position).direction_to(gaze) * _here().basis
		var yaw := atan2(-to.x, -to.z)
		want = Vector2(clampf(yaw, -1.2, 1.2), clampf(-asin(clampf(to.y, -1.0, 1.0)), -0.5, 0.45)) if absf(yaw) < 2.2 else Vector2.ZERO
	var dip := 0.0
	var toss := 0.0
	var heave := 0.0
	if _gesture != "":
		_gesture_t += delta
		var k := clampf(_gesture_t / float(LASTS[_gesture]), 0.0, 1.0)
		var swell := sin(PI * k)
		match _gesture:
			"nod", "talk": want.y += sin(TAU * k * (2.0 if _gesture == "nod" else 1.5)) * 0.16 * swell
			"bow", "pick": dip = swell
			"wave", "point": toss = swell
			"cheer": heave = absf(sin(TAU * k)) * (1.0 - k)
			"hurt": want.x += sin(TAU * k * 3.0) * 0.3
		if k >= 1.0:
			_gesture = ""
	want.y += dip * 0.7 - toss * 0.3
	_head_at = _head_at.lerp(want, 1.0 - exp(-delta * 4.5))
	var big := clampf(float(look.size), 0.4, 2.5)
	phase = fposmod(phase + delta * pace * 0.75 / big, 1.0)
	var going := smoothstep(0.1, 0.8, pace)
	var breath := sin(time * TAU / (3.4 + big)) * (0.008 if state != "sleep" else 0.016)
	_rig.basis = Basis.from_euler(Vector3(dip * 0.08, sin(TAU * phase) * 0.035 * going, sin(TAU * phase) * 0.05 * going)) \
		* Basis.from_scale(Vector3(1.0 - breath * 0.5 + _hop * 0.05, 1.0 + breath - _hop * 0.16, 1.0 - breath * 0.5))
	_rig.position.y = (absf(sin(TAU * phase)) * 0.05 * going + heave * 0.18) * big
	if _neck:
		_neck.transform.basis = _trunk.data.marks.neck.basis * Basis.from_euler(Vector3(-_head_at.y, _head_at.x, -_head_at.x * 0.12))
	if _tail:
		var wag := 0.18 + 0.5 * toss + 0.3 * going
		_tail.transform.basis = _trunk.data.marks.tail.basis * Basis(Vector3.UP, sin(time * (1.3 + 9.0 * toss)) * wag)
