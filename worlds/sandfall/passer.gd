extends Passer
## The three children of Clockmoon Ridge go home past the hourglass, through the snow out there, each with a paper rabbit that shines.
## Lichun is last, as always. She stops, comes up to the glass, lifts her light and looks in at whoever is looking out; then she has to run.

## How they look, here and at home: World 4 takes it from this small file, or its whole story would have to be read for the sake of three children.
const LOOKS := {
	xiaohan = {robe = 0x5F7C9C, under = 0xE6E2D8, trim = 0xDCE4EA, hat = "hood", hold = "lantern", size = 0.74, age = 0.0, eyes = "dot", cheeks = 0xD9A296, brows = "stern"},
	dahan = {robe = 0x8A6B45, under = 0xE0D6C0, hat = "fur", size = 0.80, girth = 1.28, age = 0.0, eyes = "smile", cheeks = 0xD99A86, cut = "short", legs = 0x4A4438},
	lichun = {robe = 0x86A070, under = 0xEEE8D6, hat = "buns", hold = "lantern", size = 0.62, age = 0.0, eyes = "wide", cheeks = 0xE0A596, freckles = true},
}
const GAP := 650.0                    ## metres from one to the next
const CLOSER := 380.0                 ## so far Lichun comes up to the glass
const SLOW := 0.32                    ## what is so large moves slowly: seconds of theirs to one of ours
const STAYS := 10.6                   ## seconds from when she stops until she runs
const WAITS := Vector2(4.0, 12.6)     ## in the meantime Dahan notices, and waits for her
const RUNS := 2.5                     ## times as fast as she walks
const TURNS := 3.0                    ## how quickly they turn: after a second they look nearly there
const PILLARS := 1080.0               ## metres from the middle to each of the four posts of the hourglass

## One of the three.
class Child:
	var figure: Figure
	var stands := Node3D.new()        ## where they stand, in metres of their own world
	var stick: MeshInstance3D
	var rabbit: MeshInstance3D
	var halo: MeshInstance3D
	var body: MeshInstance3D
	var behind := 0.0                 ## metres after the first of them
	var s := 0.0                      ## metres from the nearest place, below 0 before it
	var v := 0.0                      ## metres a second
	var yaw := 0.0
	var turning := 0.0                ## radians a second
	var lift := 0.0                   ## of the lantern, 0..1
	var swing := Vector2.ZERO         ## of the rabbit under its stick: angles, and how fast they change
	var swung := Vector2.ZERO

var _children: Array[Child] = []
var _snow: MultiMeshInstance3D
var _flakes: ShaderMaterial
var _inward := Vector3.ZERO
var _side := 1                        ## the hand towards the glass: -1 left, 1 right
var _stopped := -1.0                  ## seconds since Lichun stopped; below 0: she has not yet
var _here := 0.0                      ## 0..1, for the snow to begin and to end
var _clear := 1.0                      ## how far one can see them: 1 as ever, 0 the haze has them
var _leaving := false
var _laughed := false

static var _mat: ShaderMaterial


func _init(w: World) -> void:
	super(w)
	size = 780.0
	level = -130.0
	near = 1830.0
	half = 3900.0
	lost = Vector2(2450, 3200)
	pace = 112.0
	air = 0.31
	first = 14.0
	told = 1500.0
	patience = 40.0
	breast = 0.5


func build() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/giant_snow.gdshader")
	_pillars()
	for who: String in ["xiaohan", "dahan", "lichun"]:
		var c := Child.new()
		var look: Dictionary = LOOKS[who].duplicate()
		look.fine = true
		look.hold = ""                                    # tonight it is a rabbit
		c.figure = person(look)
		c.behind = GAP * _children.size()
		giant.add_child(c.stands)
		c.body = _of_snow(body(c.figure, c.stands))
		c.body.scale = Vector3.ONE * float(look.size)
		c.stick = _of_snow(shape(PropData.of("rabbit_stick").levels[0], c.stands))
		c.rabbit = _of_snow(shape(PropData.of("rabbit_hand").levels[0], c.stands))
		c.halo = lamp(Vector3.ZERO, c.stands, 760.0)
		c.figure.stepped.connect(_step.bind(c))
		_children.append(c)
	_let_snow()


## The turned posts of the hourglass as it stands in World 4: a child behind one of them is a child outside.
func _pillars() -> void:
	for i in 4:
		var a := PI * (0.25 + 0.5 * i)
		var p := shape(PropData.of("hourglass_post").levels[0], self)
		p.material_override = _mat
		p.transform = Transform3D(Basis().scaled(Vector3.ONE * 1500.0), Vector3(sin(a) * PILLARS, -510.0, -cos(a) * PILLARS))
		p.set_instance_shader_parameter("i_air", 0.32)
		p.set_instance_shader_parameter("i_polish", 1.0)
		p.set_instance_shader_parameter("i_melt", Vector4(-160, 60, 900, 2000))
		p.set_instance_shader_parameter("i_lost", Vector2(1e6, 2e6))


func _of_snow(i: MeshInstance3D) -> MeshInstance3D:
	i.material_override = _mat
	i.set_instance_shader_parameter("i_melt", Vector4(level + 10.0, level + 230.0, 1e5, 1e6))
	i.set_instance_shader_parameter("i_snow", 0.7)
	return i


func _let_snow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = QuadMesh.new()
	m.instance_count = 1300
	for i in m.instance_count:
		m.set_instance_transform(i, Transform3D())
		m.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_flakes = ShaderMaterial.new()
	_flakes.shader = load("res://shaders/giant_flakes.gdshader")
	_flakes.set_shader_parameter("u_lost", lost)
	_snow = MultiMeshInstance3D.new()
	_snow.multimesh = m
	_snow.material_override = _flakes
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.custom_aabb = AABB(Vector3(-4000, -200, -800), Vector3(8000, 2000, 1600))
	_snow.hide()
	add_child(_snow)


## ------------------------------------------------------------------ their way

## Lichun is to stop where one is looking, and nothing may stand before her: no pillar, no dune up to her sash.
func come(look: float) -> void:
	var from := world.player.global_position + Vector3.UP * 1.5
	var to := Vector3(sin(look), 0.0, -cos(look))
	var flat := Vector3(from.x, 0.0, from.z)
	var on := flat.dot(to)
	var there := flat + to * (sqrt(maxf(on * on - flat.length_squared() + (near - CLOSER) * (near - CLOSER), 0.0)) - on)
	var a := atan2(there.x, -there.z)
	for i in 60:
		var b := a + deg_to_rad(3.0) * ceilf(i * 0.5) * (1.0 if i % 2 else -1.0)
		if _open(from, b):
			a = b
			break
	var turn := 1.0 if randf() < 0.5 else -1.0
	come_by(a, turn, half)
	if not Game.has("story", "passer"):
		come_by(a, turn, minf(half, GAP + _edge()))       # only just inside the haze: later one would be looking somewhere else


## How far before the nearest place nothing is to be seen yet, from where the traveller is.
func _edge() -> float:
	var p := world.player.global_position - _mid
	p.y = 0.0
	var on := p.dot(_along)
	return sqrt(maxf(on * on - p.length_squared() + lost.y * lost.y, 0.0)) - on


func _open(from: Vector3, a: float) -> bool:
	var to := Vector3(sin(a), 0.0, -cos(a)) * (near - CLOSER) - from
	var way := Vector2(to.x, to.z).normalized()
	for i in 4:
		var b := PI * (0.25 + 0.5 * i)
		if absf(way.angle_to(Vector2(sin(b) * PILLARS - from.x, -cos(b) * PILLARS - from.z))) < 0.24:
			return false
	var up := (level + 0.38 * size - from.y) / Vector2(to.x, to.z).length()
	for i in range(1, 60):
		var r := i * 14.0
		var p := Vector2(from.x, from.z) + way * r
		if p.length() > 600.0:
			break
		if world.land.y_at(p.x, p.y) > from.y + up * r:
			return false
	return true


func come_by(a: float, turn: float, before: float) -> void:
	_inward = -Vector3(sin(a), 0.0, -cos(a))
	_side = 1 if turn > 0.0 else -1
	_stopped = -1.0
	_laughed = false
	_here = 0.0
	_leaving = false
	_clear = 1.0
	for c in _children:
		c.s = -before + GAP - c.behind
		c.v = pace
		c.lift = 0.0
		c.turning = 0.0
		c.figure.old = 0.0
		c.figure.gaze = Vector3.INF
		c.yaw = atan2(-cos(a) * turn, -sin(a) * turn)
	super(a, turn, before)
	_snow.transform = Transform3D(Basis(_along, Vector3.UP, _along.cross(Vector3.UP)), _mid + _inward * 150.0)
	_snow.show()


func go_away() -> void:
	super()
	_snow.hide()


## The haze closes over them within some seconds.
func leave() -> void:
	_leaving = passing


func pose(delta: float) -> void:
	if _leaving:
		_clear -= delta / 2.5
		if _clear <= 0.0:
			go_away()
			return
	_here = clampf(minf(_here + delta / 5.0, (half - at) / 600.0), 0.0, 1.0) * _clear
	var last := _children[2]
	if _stopped >= 0.0:
		_stopped += delta
	elif last.s > -72.0:
		_stopped = 0.0
	for c in _children:
		_go(c, delta)
	_look_in(last, delta)
	_flakes.set_shader_parameter("u_here", _here)
	_flakes.set_shader_parameter("u_flame", _light(last))


func _go(c: Child, delta: float) -> void:
	var last := c == _children[2]
	var stays := _stopped >= 0.0 and _stopped < STAYS
	var want := pace
	if last:
		var late := _children[1].s - GAP - c.s
		want = 0.0 if stays else pace * (1.0 + (RUNS - 1.0) * smoothstep(30.0, 260.0, late)) if _stopped > 0.0 else pace
	elif c.behind > 0.0:
		want = 0.0 if _stopped > WAITS.x and _stopped < WAITS.y else pace
	else:
		want = pace * (0.55 if _stopped > WAITS.x and _stopped < WAITS.y else 1.0)
	c.v = lerpf(c.v, want, 1.0 - exp(-delta * 1.6))
	c.s += c.v * delta
	var place_ := _mid + _along * c.s
	var way := _along
	if last:
		place_ += _inward * CLOSER * _nearing(c.s)
		way += _inward * CLOSER * (_nearing(c.s + 20.0) - _nearing(c.s - 20.0)) / 40.0
	if last and stays:
		way = _eye() - place_
	elif c.behind > 0.0 and not last and _stopped > WAITS.x and _stopped < WAITS.y - 0.6:
		way = _children[2].stands.position - place_ + _inward * 260.0
	# somebody so large turns without haste, and does not begin or end it with a jerk
	var off := angle_difference(atan2(-way.x, -way.z), c.yaw)
	var push := (c.turning + off * TURNS) * delta
	c.turning = (c.turning - push * TURNS) * exp(-delta * TURNS)
	c.yaw += (off + push) * exp(-delta * TURNS) - off
	c.stands.transform = Transform3D(Basis(Vector3.UP, c.yaw).scaled(Vector3.ONE * size), place_)
	c.figure.speed = c.v / size / SLOW
	_carry(c, delta)
	c.figure.advance(delta * SLOW)
	c.figure.position.x = -c.s / size                     # a hem and a sleeve feel that they move
	_hang(c, delta)


## 0 on their way, 1 where Lichun stands and looks.
func _nearing(s: float) -> float:
	return smoothstep(-1300.0, -60.0, s) * smoothstep(1500.0, 40.0, s)


func _eye() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else world.player.global_position + Vector3.UP


## The lantern hand reaches out before them, and up when there is something to see.
func _carry(c: Child, delta: float) -> void:
	var up := 1.0 if c == _children[2] and _stopped > 0.7 and _stopped < STAYS - 1.2 else 0.0
	c.lift = lerpf(c.lift, up, 1.0 - exp(-delta * 1.5))
	var tall: float = c.figure.look.size
	var hand := Vector3(0.265, 0.86, -0.245).lerp(Vector3(0.34, 0.97, -0.24), c.lift) * tall
	c.figure.holds[0 if _side < 0 else 1] = hand * Vector3(_side, 1, 1)
	c.figure.holds[1 if _side < 0 else 0] = Vector3.INF


## The stick lies in the hand, and the rabbit swings under its end.
func _hang(c: Child, delta: float) -> void:
	var f := c.figure
	var hand := f.global_transform.affine_inverse() * f.point("left" if _side < 0 else "right")
	var out := Vector3(0.22 * _side, 0.42, -1.0).lerp(Vector3(0.60 * _side, 0.42, -0.75), c.lift).normalized()
	c.stick.transform = Transform3D(Basis.looking_at(out), hand)
	var beat := sin(f.phase * TAU) * smoothstep(0.05, 0.6, f.pace)
	var pull := Vector2(0.10 * beat + 0.05 * minf(f.pace, 2.0), 0.13 * beat + 0.02 * sin(f.time * 1.7))
	c.swung += ((pull - c.swing) * 9.0 - c.swung * 1.3) * delta
	c.swing += c.swung * delta
	c.rabbit.transform = Transform3D(Basis.from_euler(Vector3(c.swing.x, 0.35 * _side * c.lift, c.swing.y)), c.stick.transform * PropData.of("rabbit_stick").marks.end.origin)
	c.halo.position = c.rabbit.transform * PropData.of("rabbit_hand").marks.flame.origin
	var fire := _light(c)
	for i: MeshInstance3D in [c.body, c.stick, c.rabbit]:
		i.set_instance_shader_parameter("i_flame", fire)
		i.set_instance_shader_parameter("i_lost", lost * _clear)
	c.halo.set_instance_shader_parameter("i_lost", lost * _clear)


func _light(c: Child) -> Vector4:
	var p := c.stands.transform * c.halo.position
	return Vector4(p.x, p.y, p.z, 0.40 * size)


## Lichun bends down to the glass and looks the traveller in the face. She blinks, puts her head on one side, and laughs.
func _look_in(c: Child, delta: float) -> void:
	var f := c.figure
	var t := _stopped
	var bend := smoothstep(1.6, 3.8, t) * smoothstep(STAYS - 0.4, STAYS - 2.0, t)
	f.old = 1.25 * bend
	f.gaze = f.global_transform * (c.stands.transform.affine_inverse() * _eye()) if t > 0.0 and t < STAYS - 0.6 else Vector3.INF
	if t < 0.0 or t > STAYS + 2.0 or delta <= 0.0:
		return
	var bones := f.find_child("Bones", true, false) as Skeleton3D
	var tilt := -0.24 * _side * smoothstep(5.2, 6.6, t) * smoothstep(STAYS, STAYS - 1.4, t)
	var neck := bones.get_bone_pose(FigureBuild.HEAD).origin
	var turn := Transform3D(Basis(), neck) * Transform3D(Basis(Vector3.BACK, tilt), Vector3.ZERO) * Transform3D(Basis(), -neck)
	for b: int in [FigureBuild.HEAD, FigureBuild.HAT, FigureBuild.EYES]:
		bones.set_bone_pose(b, turn * bones.get_bone_pose(b))
	if not _laughed and t > 7.0:
		_laughed = true
		Sound.play("giant_giggle", c.stands.position + Vector3.UP * 0.7 * size)


func _step(_left: bool, c: Child) -> void:
	if passing and absf(c.s) < 2300.0:
		Sound.play("giant_snow", c.stands.position, -5.0 if c != _children[2] else -2.0 if c.v < pace * 1.4 else -6.0)
