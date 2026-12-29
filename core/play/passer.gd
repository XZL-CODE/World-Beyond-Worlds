class_name Passer
extends Node3D
## Somebody of the next world goes by outside this one, as large as a mountain: one whom the traveller is going to meet out there at true size.
## They come out of the haze on one side and are lost in it on the other: for the first time soon after the first lamp burns, and where one
## is looking just then; after that every few minutes. worlds/<id>/passer.gd extends this: numbers in _init(), shapes in build(), life in pose().

var world: World
var size := 230.0                     ## as many times larger than life
var level := 0.0                      ## metres: the ground or the water they go on
var water := false                    ## it is water, and has an image of them
var near := 1850.0                    ## metres from the middle of the world when they are nearest
var half := 4100.0                    ## and how far there is to go from there until nothing is left of them
var lost := Vector2(2300, 3350)       ## metres from the eye between which the haze takes them
var pace := 46.0                      ## metres a second: what is so large looks slow
var free := Vector2(0, 360)           ## where they can pass, degrees clockwise from north; the second may be above 360
var front := 0.0                      ## metres from their middle to the one who goes first
var patience := 0.0                   ## the first time they set out as soon as no hill hides them where one is looking, or after so many seconds more. 0: they never ask
var breast := 1.5                     ## metres of their own world: what is higher than this must be seen above that hill
var first := 20.0                     ## seconds from the first lamp to the first time
var pause := Vector2(240, 420)        ## seconds from one time to the next
var air := 0.25                       ## how much of the haze lies before them
var told := 2300.0                    ## metres before the nearest place where they are out of the haze, and "<world>.toast.passer" is said once, as long as somebody is to be seen

var giant := Node3D.new()             ## what goes by. Forward is -z, and one unit is a metre of their own world
var image := Node3D.new()             ## the same in the water
var passing := false
var at := 0.0                         ## metres from the nearest place, below 0 before it

var _mid := Vector3.ZERO
var _along := Vector3.FORWARD
var _wait := 0.0
var _lifted := 1.0                    ## how far the haze has opened, see _thin()
var _hazy: Array[MeshInstance3D] = []
var _eyed := 0.0                      ## seconds the traveller has been looking their way


func _init(w: World) -> void:
	world = w
	name = "Passer"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	add_child(giant)
	add_child(image)
	build()
	giant.hide()
	image.hide()
	_wait = first


## Everything that goes by, with shape(), person(), body() and lamp() as children of giant (and of image).
func build() -> void:
	pass


## Every frame while they pass: puts giant where place() says, moves its parts, makes the sounds.
func pose(_delta: float) -> void:
	giant.transform = place()


## Where they are now, upright, looking the way they go, and as large as they are.
func place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-_along.x, -_along.z)).scaled(Vector3.ONE * size), _mid + _along * at)


## What stands at this place, as its image in the water.
func mirrored(t: Transform3D) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3.UP * level * 2.0) * t


## A mesh in the hazy material of the outer world. lit: how bright a lamp of theirs shines on it, where its model says so.
func shape(m: Mesh, on: Node3D, lit := 0.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = Beyond.haze()
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.extra_cull_margin = size
	i.set_instance_shader_parameter("i_air", air)
	i.set_instance_shader_parameter("i_lamp", lit)
	i.set_instance_shader_parameter("i_lost", lost)
	if water:
		i.set_instance_shader_parameter("i_water", level)
		i.set_instance_shader_parameter("i_mirror", 1.0 if on == image or image.is_ancestor_of(on) else -1.0)
	on.add_child(i)
	_hazy.append(i)
	return i


## A person among them. Lives hidden somewhere below, is moved by advance() like any other Figure, and lends the giant body its bones.
func person(look: Dictionary) -> Figure:
	var f := Figure.make(look)
	f.set_process(false)
	f.position.y = -3000.0
	f.hide()
	add_child(f)
	return f


func body(f: Figure, on: Node3D) -> MeshInstance3D:
	var b := shape(f.build.mesh, on)
	b.skin = f.build.skin
	b.skeleton = b.get_path_to(f.find_child("Bones", true, false))
	return b


## The flame of a lantern, a small sun in the haze. width: metres in here, halo and all.
func lamp(place_: Vector3, on: Node3D, width := 400.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = QuadMesh.new()
	i.material_override = _flame()
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	i.position = place_
	i.set_instance_shader_parameter("i_width", width)
	i.set_instance_shader_parameter("i_lost", lost)
	on.add_child(i)
	_hazy.append(i)
	return i


static var _fire: ShaderMaterial

static func _flame() -> ShaderMaterial:
	if _fire == null:
		_fire = ShaderMaterial.new()
		_fire.shader = load("res://shaders/giant_lamp.gdshader")
	return _fire


## Sets out so that they come by where somebody looks who looks this way: radians, 0 is north, clockwise.
func come(look: float) -> void:
	var from := deg_to_rad(free.x)
	var to := deg_to_rad(free.y)
	if patience > 0.0 and not Game.has("story", "passer"):
		_appear(look, from, to)
		return
	var a := from + fposmod(look - from, TAU)
	var turn := 1.0 if randf() < 0.5 else -1.0
	if a > to:
		# they cannot pass there, but they can come from there
		turn = 1.0 if absf(angle_difference(from, a)) < absf(angle_difference(to, a)) else -1.0
		a = from if turn > 0.0 else to
	come_by(a, turn, half)


## The first time nobody knows yet that there is something to look out for, and half a minute later one would be looking somewhere else.
## So the haze opens there within some seconds, and there they are already, on their way.
func _appear(look: float, from: float, to: float) -> void:
	var aside := atan(maxf(told - front, 0.0) * 0.6 / near)
	var turn := 1.0 if randf() < 0.5 else -1.0
	var a := from + fposmod(look + turn * aside - from, TAU)
	if a > to:
		turn = -turn
		a = from + fposmod(look + turn * aside - from, TAU)
	if a > to:
		turn = 1.0 if absf(angle_difference(from, a)) < absf(angle_difference(to, a)) else -1.0
		a = from if turn > 0.0 else to
	come_by(a, turn, front + maxf(told - front, 0.0) * 0.6)
	_thin(0.42)


## The haze stands right before them, 0.42, or as far off as ever, 1.
func _thin(far: float) -> void:
	_lifted = far
	for i in _hazy:
		i.set_instance_shader_parameter("i_lost", lost * far)


## Would one see them above the hills, looking this way?
func _open_air(look: float) -> bool:
	var from := world.player.cam.global_position
	var way := Vector2(sin(look), -cos(look))
	var up := (level + breast * size - from.y) / near
	for i in range(1, 60):
		var p := Vector2(from.x, from.z) + way * i * 12.0
		if world.land.y_at(p.x, p.y) > from.y + up * i * 12.0:
			return false
	return true


func _open_wide(look: float) -> bool:
	return _open_air(look) and _open_air(look - 0.2) and _open_air(look + 0.2)


## Whether it is time for them at all.
func _may_come() -> bool:
	return Game.count("lamp") > 0


## They come by in this direction, radians clockwise from north, clockwise or (-1) the other way round, and have so many metres to go to there.
func come_by(a: float, turn: float, before: float) -> void:
	_mid = Vector3(sin(a), 0.0, -cos(a)) * near + Vector3.UP * level
	_along = Vector3(cos(a), 0.0, sin(a)) * turn
	at = -before
	passing = true
	if _lifted < 1.0:
		_thin(1.0)
	giant.show()
	image.visible = water
	pose(0.0)


## Does the traveller look their way? What is said about them is said to whoever has them before their eyes.
func _in_sight() -> bool:
	return _looks_at(_mid + _along * at)


func _looks_at(p: Vector3) -> bool:
	var to := p - world.player.cam.global_position
	return absf(angle_difference(-world.player.cam.yaw, atan2(to.x, -to.z))) < 0.6 and absf(world.player.cam.pitch) < 0.4


## Have they had them before their eyes for a moment, and not only a hill with somebody behind it?
func _looked(delta: float) -> bool:
	var to := _mid + _along * at - world.player.cam.global_position
	_eyed = _eyed + delta if _in_sight() and (patience <= 0.0 or _open_air(atan2(to.x, -to.z))) else 0.0
	return _eyed > 0.5


func go_away() -> void:
	passing = false
	Game.note("story", "passed", Vector3.INF, 0)          # from now on people have something to tell, see Folk.chat()
	giant.hide()
	image.hide()
	_wait = randf_range(pause.x, pause.y)


func _process(delta: float) -> void:
	if passing:
		at += pace * delta
		if _lifted < 1.0:
			_thin(minf(_lifted + delta / 10.0, 1.0))
		if at > half:
			go_away()
			return
		pose(delta)
		if at > -told and _lifted == 1.0 and at < half * 0.7 and not Game.has("story", "passer") and world.player and not world.player.held and _looked(delta):
			Game.note("story", "passer", Vector3.INF, 0)
			Ui.toast(world.id + ".toast.passer")
	elif world.player and _may_come() and not world.player.held:
		_wait -= delta
		if _wait <= 0.0 and (_wait < -patience or Game.has("story", "passer") or _open_wide(-world.player.cam.yaw)):
			come(-world.player.cam.yaw)
