extends Node
## Whoever carries this lantern: their shadow stands on the paper, taller than any horn of salt, and does what the traveller does, at the same
## moment, for it is the traveller. The bones are those of the player's own figure, the hat, the umbrella and the lantern with them;
## the scarf blows in the wind that goes outside. Nobody says so; one finds out.
##
## An outline is drawn in a room of its own (_room), seen along the line from the eye to the paper, made soft (_soft), and the painted sky
## lays it on the paper (bearer() in shaders/candlestar_heaven.gdshaderinc). So the ribs stand before it, and it lies in the water too.

const PICTURE := 768                  ## pixels
const FRAME := 2.9                    ## metres of the traveller's size that the picture shows
const FOOT := 0.42                    ## and where their feet are in it, from its lower edge
const TALL := 0.36                    ## how tall the shadow is for every metre to the paper: so its hat is seen without looking up
const SUNK := 0.12                    ## so much of it is below the horizon, or its hem would hang in the air over the haze
const PERSON := 1.5                   ## metres from the traveller's feet to the point of the hat
const PAPER := 598.0                  ## metres from the middle to the paper
const BAYS := 18                      ## of the lantern: it stands between two of the great staves
const LEAP := 0.14                    ## of its own height: the most it leaves the ground by, however high one flies, or it would leave the picture
const AFAR := 0.65                    ## so much of its size is left when one glides or flies high: a head without a hat would be seen otherwise, and no umbrella
const COMES := 17.0                   ## seconds until it has risen over the horizon
const PALES := 13.0
const WIND := 3.3                     ## metres a second, outside

var world: World
var first := 14.0                     ## seconds from the first lamp to the first time
var stay := Vector2(75, 115)          ## how long it stands there
var pause := Vector2(210, 360)        ## seconds from one time to the next
var passing := false
var at := 0.0                         ## how much of it is there, 0..1

var _room := SubViewport.new()
var _soft := SubViewport.new()
var _look := ShaderMaterial.new()     ## makes it soft
var _eye := Camera3D.new()
var _body := MeshInstance3D.new()
var _umbrella := FigureUmbrella.new()
var _tails: Array[Scarf] = [Scarf.new(1.22, 0.128, 0xC8321E, 0.7, -0.35), Scarf.new(0.98, 0.115, 0xC8321E, 3.0, 0.55)]
var _who: Figure
var _bones: Skeleton3D
var _angle := 0.0                     ## where on the paper, clockwise from north
var _size := 500.0                    ## metres from its feet to the point of its hat
var _from := Vector3.ZERO             ## where the traveller was when it came
var _aside := 0.0
var _up := 0.0                        ## how far it has risen
var _left := 0.0                      ## seconds it still stands
var _pales := PALES
var _wait := 0.0
var _high := 0.0                      ## metres the traveller is off the ground
var _was_y := 0.0


func _init(w: World) -> void:
	world = w
	name = "Bearer"
	process_priority = 30                 # after the traveller, the camera and the hour


func _ready() -> void:
	for v: SubViewport in [_room, _soft]:
		v.size = Vector2i.ONE * PICTURE
		v.transparent_bg = true
		v.gui_disable_input = true
		v.positional_shadow_atlas_size = 0
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_room.own_world_3d = true
	_soft.disable_3d = true
	add_child(_soft)
	_soft.add_child(_room)                # what lies inside is drawn first
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/candlestar_bearer.gdshader")
	_body.material_override = ink
	_body.extra_cull_margin = 4.0
	for n: Node3D in [_eye, _body, _umbrella, _tails[0], _tails[1]]:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_room.add_child(n)
	_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	_eye.size = FRAME
	_eye.near = 0.1
	_eye.far = 24.0
	_eye.make_current()
	var sheet := TextureRect.new()
	sheet.texture = _room.get_texture()
	sheet.size = Vector2.ONE * PICTURE
	_look.shader = load("res://shaders/candlestar_bearer_soft.gdshader")
	sheet.material = _look
	_soft.add_child(sheet)
	_wait = first


## Comes up over the horizon where somebody looks who looks this way, or beside it: not behind the flame, not behind a hill, not close by.
func come(look: float) -> void:
	var eye := _seen_from()
	var sun := Hours.sun_dir(world.sky.now.sun)
	var best := INF
	var where := 0.0
	for i in BAYS:
		var a := i * TAU / BAYS
		var to := _on_paper(a) - eye
		var way := atan2(to.x, -to.z)
		var far := Vector2(to.x, to.z).length()
		var cost := absf(angle_difference(way, look)) + 4.0 * maxf(0.0, 0.40 - absf(angle_difference(way, atan2(sun.x, -sun.z))))
		cost += smoothstep(420.0, 200.0, far) * 2.0 + smoothstep(0.10, 0.30, _hidden(eye, to, far)) * 2.0
		if cost < best:
			best = cost
			where = a
	come_at(where)


## Takes the traveller's body, and draws it once, unseen: what draws it is made ready while the world opens, not when the shadow comes.
func _put_on() -> void:
	_who = world.player.figure
	_bones = _who.find_child("Bones", true, false)
	_body.mesh = _who.build.mesh
	_body.skin = _who.build.skin
	_body.skeleton = _body.get_path_to(_bones)
	for v: SubViewport in [_room, _soft]:
		v.render_target_update_mode = SubViewport.UPDATE_ONCE


## Comes at this place on the paper, clockwise from north.
func come_at(a: float) -> void:
	if _bones == null:
		_put_on()
	for v: SubViewport in [_room, _soft]:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not _who.stepped.is_connected(_on_step):
		_who.stepped.connect(_on_step)
		world.player.landed.connect(_on_landed)
	_angle = a
	_from = world.player.global_position
	_was_y = _from.y
	_aside = 0.0
	_high = 0.0
	_up = 0.0
	at = 0.0
	_left = randf_range(stay.x, stay.y)
	_pales = PALES
	_size = TALL * clampf((_on_paper(a) - _seen_from()).length(), 420.0, 960.0)
	passing = true


## Does the traveller look that way? What is said about it is said to whoever has it before their eyes.
func _in_sight() -> bool:
	var to := _on_paper(_angle) - world.player.cam.global_position
	return absf(angle_difference(-world.player.cam.yaw, atan2(to.x, -to.z))) < 0.6 and absf(world.player.cam.pitch) < 0.4


## Fades from the paper within so many seconds.
func pale(seconds := PALES) -> void:
	_left = 0.0
	_pales = maxf(seconds, 0.01)


func _gone() -> void:
	passing = false
	Game.note("story", "passed", Vector3.INF, 0)          # see Folk.chat()
	at = 0.0
	_wait = randf_range(pause.x, pause.y)
	for v: SubViewport in [_room, _soft]:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	world.heavens.shade(_soft.get_texture(), Vector4.ZERO, Vector4.ZERO)


func _process(delta: float) -> void:
	var p := world.player
	if p == null:
		return
	if _bones == null:
		_put_on()
	if not passing:
		if Game.count("lamp") > 0 and not p.held and not world.great:
			_wait -= delta
			if _wait <= 0.0:
				come(-p.cam.yaw)
		return
	_up = minf(1.0, _up + delta / COMES)
	if _up >= 1.0:
		_left -= delta
	if _left > 0.0:
		at = smoothstep(0.0, 0.55, _up)
	else:
		at = move_toward(at, 0.0, delta / _pales)
		if at <= 0.0:
			_gone()
			return
	_follow(delta)
	if _up > 0.8 and _left > 0.0 and not Game.has("story", "passer") and not p.held and _in_sight():
		Game.note("story", "passer", Vector3.INF, 0)
		Ui.toast(world.id + ".toast.passer")


## The same body, seen along the way one looks at the paper; and where on the paper it is now.
func _follow(delta: float) -> void:
	var p := world.player
	var me := p.global_position
	# off the ground as they are, and never to jerk where the ground falls away under them
	var ground := maxf(world.land.y_at(me.x, me.z), 0.0)
	if p.is_on_floor() or p.mode in [Player.Mode.RIDE, Player.Mode.SWIM, Player.Mode.WALK]:
		_high = lerpf(_high, 0.0, 1.0 - exp(-delta * 22.0))
	else:
		_high = maxf(0.0, _high + clampf(me.y - _was_y, -2.0, 2.0))
		_high = lerpf(_high, maxf(me.y - ground, 0.0), 1.0 - exp(-delta * 1.2))
	_was_y = me.y
	var eye := _seen_from()
	var right := Vector3(cos(_angle), 0, sin(_angle))
	# it runs in its place: a whole walk along the shore moves it by no more than its own shoulder
	_aside = lerpf(_aside, 40.0 * tanh((me - _from).dot(right) * 0.5 / 40.0), 1.0 - exp(-delta * 3.0))
	var foot := _on_paper(_angle + _aside / PAPER)
	var look := (foot - eye) * Vector3(1, 0, 1)
	var far := look.length()
	look /= far
	var here := _who.get_global_transform_interpolated() if _who.is_physics_interpolated_and_enabled() else _who.global_transform
	var rig: Transform3D = here * (_bones.get_parent() as Node3D).transform
	_body.global_transform = rig
	_eye.look_at_from_position(here.origin + Vector3.UP * (FRAME * 0.5 - FOOT) - look * 12.0, here.origin + Vector3.UP * (FRAME * 0.5 - FOOT))
	_dress(rig, here, look.cross(Vector3.UP), delta)
	var lamp := _eye.unproject_position(_who.point("lantern")) / PICTURE
	_look.set_shader_parameter("u_lamp", Vector4(lamp.x, lamp.y, 0.030, float(_who.holding() != 0)))
	var tall := _size * lerpf(AFAR, 1.0, exp(-maxf(_high - 2.5, 0.0) / 5.0))
	var whole := tall * FRAME / PERSON
	var rise := (1.0 - smoothstep(0.0, 1.0, _up)) * -0.90 + LEAP * (1.0 - exp(-_high / 1.3))
	foot.y = (rise - SUNK) * tall - whole * FOOT / FRAME
	var near := smoothstep(110.0, 230.0, far)           # from close to the paper it would be nothing but a stain
	world.heavens.shade(_soft.get_texture(), Vector4(foot.x, foot.y, foot.z, whole), Vector4(eye.x, eye.y, eye.z, at * near))


## Umbrella as the figure has it, and two tails of a scarf, tied where the figure's are.
func _dress(rig: Transform3D, here: Transform3D, right: Vector3, delta: float) -> void:
	var own: FigureUmbrella = _bones.get_parent().get_node("Umbrella")
	_umbrella.visible = own.visible
	if _umbrella.open != own.open:
		_umbrella.open = own.open
	_umbrella.global_transform = rig * own.transform
	var body := rig * _bones.get_bone_pose(FigureBuild.CHEST)
	var gust := 1.0 + 0.30 * sin(_who.time * 0.7) + 0.15 * sin(_who.time * 1.9)
	var wind := (right + Vector3.UP * 0.30) * WIND * gust
	wind += world.player.velocity * Vector3(0.85, 0, 0.85)          # it runs in its place: the scarf is not blown at whoever looks, where nobody would see it
	for i in 2:
		var s := i * 2 - 1
		var knot := FigureBuild.TAILS + Vector3(0.012 + 0.030 * s, -0.012 + 0.010 * i, 0.012)
		var away := (body.basis * Vector3(0.25 * s, -0.2, 1.0) + right).normalized()
		_tails[i].pull(body * (knot - FigureBuild.WAIST), away, body.basis.x.normalized(), wind, body, _who.look.size, here.origin.y if _who.grounded else here.origin.y - 40.0, delta)


func _on_paper(a: float) -> Vector3:
	return Vector3(sin(a), 0, -cos(a)) * PAPER


func _seen_from() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else world.player.global_position


## How high the land stands before the paper there, as a slope.
func _hidden(eye: Vector3, to: Vector3, far: float) -> float:
	var most := 0.0
	var d := 12.0
	while d < far:
		var p := eye + to * d / far
		most = maxf(most, (world.land.y_at(p.x, p.z) - eye.y) / d)
		d *= 1.12
	return most


## Their footfall, felt more than heard.
func _on_step(_left_foot: bool) -> void:
	if at > 0.3:
		Sound.play("giant_tread", _on_paper(_angle), linear_to_db(at) - 3.0)


func _on_landed(speed: float) -> void:
	if at > 0.3 and speed > 4.0:
		Sound.play("giant_tread", _on_paper(_angle), linear_to_db(at) + 1.0, 0.84)
