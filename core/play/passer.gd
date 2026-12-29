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
var first := 20.0                     ## seconds from the first lamp to the first time
var pause := Vector2(240, 420)        ## seconds from one time to the next
var air := 0.25                       ## how much of the haze lies before them
var told := 2300.0                    ## metres before the nearest place where they are out of the haze, and "<world>.toast.passer" is said once

var giant := Node3D.new()             ## what goes by. Forward is -z, and one unit is a metre of their own world
var image := Node3D.new()             ## the same in the water
var passing := false
var at := 0.0                         ## metres from the nearest place, below 0 before it

var _mid := Vector3.ZERO
var _along := Vector3.FORWARD
var _wait := 0.0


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
	var a := from + fposmod(look - from, TAU)
	var turn := 1.0 if randf() < 0.5 else -1.0
	if a > to:
		# they cannot pass there, but they can come from there
		turn = 1.0 if absf(angle_difference(from, a)) < absf(angle_difference(to, a)) else -1.0
		a = from if turn > 0.0 else to
	come_by(a, turn, half)


## They come by in this direction, radians clockwise from north, clockwise or (-1) the other way round, and have so many metres to go to there.
func come_by(a: float, turn: float, before: float) -> void:
	_mid = Vector3(sin(a), 0.0, -cos(a)) * near + Vector3.UP * level
	_along = Vector3(cos(a), 0.0, sin(a)) * turn
	at = -before
	passing = true
	giant.show()
	image.visible = water
	pose(0.0)


func go_away() -> void:
	passing = false
	giant.hide()
	image.hide()
	_wait = randf_range(pause.x, pause.y)


func _process(delta: float) -> void:
	if passing:
		at += pace * delta
		if at > half:
			go_away()
			return
		pose(delta)
		if at > -told and not Game.has("story", "passer") and world.player and not world.player.held:
			Game.note("story", "passer", Vector3.INF, 0)
			Ui.toast(world.id + ".toast.passer")
	elif Game.count("lamp") > 0 and world.player and not world.player.held:
		_wait -= delta
		if _wait <= 0.0:
			come(-world.player.cam.yaw)
