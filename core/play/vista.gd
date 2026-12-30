class_name Vista
extends Node3D
## A place to stand and look. Stepping onto it for the first time shows two lines of a poem (text "<world>.vista.<id>.1", ".2").
## A flat round stone with a ring cut into it. While nobody has stood there the ring glows and a breath of light rises from it.

const RADIUS := 0.95
const TOP := 0.195                    ## the stone's face
const NEAR := 13.0                    ## metres from which a newcomer is told what the stone is for
const MARK := Color(1.0, 0.74, 0.40, 0.8)

var id := ""
var world: World
var toward := Vector3.ZERO           ## what there is to see
var spot: Spot

var _mark: MeshInstance3D
var _breath: MeshInstance3D
var _seen := false


func _init(vista_id := "") -> void:
	id = vista_id
	name = "Vista_" + vista_id


func _ready() -> void:
	if PropData.exists("vista_stone"):
		var p := Prop.make("vista_stone")
		p.rotation.y = atan2(position.x - toward.x, position.z - toward.z)
		add_child(p)
	spot = Spot.new("ui.use.look", 1.6, _look)
	add_child(spot)
	_seen = Game.has("vista", id)
	spot.enabled = _seen
	if not _seen:
		_mark = Fx.gleam(MARK, 1.5, 0.22, true)
		_mark.position.y = TOP + 0.015
		_mark.layers = World.GUIDE
		add_child(_mark)
		_breath = Fx.column(MARK, 0.55, 3.4)
		_breath.position.y = TOP
		_breath.set_instance_shader_parameter("i_on", 0.16)
		_breath.layers = World.GUIDE
		add_child(_breath)
	set_physics_process(not _seen)


func _physics_process(_delta: float) -> void:
	var who := world.player if world else null
	if who == null or who.held:
		return
	var d := who.global_position - global_position
	if d.length() < NEAR:
		world.tip("vista")
	if d.y > -0.4 and d.y < 0.9 and Vector2(d.x, d.z).length() < RADIUS and who.is_on_floor():
		set_physics_process(false)
		_first()


func _first() -> void:
	_seen = true
	Sound.play("vista", global_position)
	Fx.ring(global_position, 5.0, Color(1.0, 0.80, 0.50, 0.8), 1.8)
	_mark.queue_free()
	Fx.fade(_breath, 0.0, 2.5).finished.connect(_breath.queue_free)
	_remember()
	await _look()
	spot.enabled = true


func _remember() -> void:
	await get_tree().create_timer(1.8, false).timeout
	Game.note("vista", id, global_position)


## The camera turns to what there is to see, and the lines come.
func _look() -> void:
	var who := world.player
	who.hold(true)
	var d := toward - who.global_position
	var yaw := who.rotation.y + wrapf(atan2(-d.x, -d.z) - who.rotation.y, -PI, PI)
	create_tween().tween_property(who, "rotation:y", yaw, 0.9).set_trans(Tween.TRANS_SINE)
	who.figure.gaze = toward
	who.cam.face(toward, 1.6)
	await get_tree().create_timer(1.0, false).timeout
	_let_go(who)
	var key := "%s.vista.%s." % [world.id, id]
	await Ui.poem([key + "1", key + "2"] as Array[String])


## The hands get the traveller back before the poem is over.
func _let_go(who: Player) -> void:
	await get_tree().create_timer(2.0, false).timeout
	who.figure.gaze = Vector3.INF
	who.hold(false)
