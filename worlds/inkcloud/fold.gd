extends Node3D
## The ink boat. It lies at the edge of an isle and leaves for the white; there the paper has a fold, and another shore is close by.

signal landed(where: String)

const OUT := 26.0                     ## metres it slides before the white closes round it

var world: World
var berths: Dictionary = {}           ## name -> [the boat as it lies, bow to the white; where one steps ashore]
var lies := ""                        ## where it is now, "" while it is away
var goes := ""                        ## where it will go

var _boat: Prop
var _seat: Node3D
var _spot: Spot
var _t := 0.0
var _slip := 0.0                      ## metres out from the berth


func _init() -> void:
	name = "Fold"


func setup() -> void:
	_boat = Prop.make("ink_boat")
	_boat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # rocked and sent off in _process
	add_child(_boat)
	_seat = Node3D.new()
	_seat.transform = _boat.data.marks.seat
	_seat.position.y -= 0.02
	_boat.add_child(_seat)
	_spot = Spot.new("ui.use.board", 4.2, _cross)
	_spot.rank = 1
	add_child(_spot)
	_boat.visible = false
	_spot.enabled = false


## Lets it lie here and wait to go there.
func lie(where: String, to: String) -> void:
	lies = where
	goes = to
	_slip = 0.0
	_boat.visible = true
	_spot.position = berths[where][1]
	_spot.enabled = true
	_place()


func shore() -> Vector3:
	return berths[lies][1] if lies != "" else Vector3.INF


func _process(delta: float) -> void:
	if _boat.visible:
		_t += delta
		_place()


func _place() -> void:
	var b: Transform3D = berths[lies][0]
	_boat.transform = Transform3D(b.basis * Basis.from_euler(Vector3(0.02 * sin(_t * 1.1), 0, 0.035 * sin(_t * 0.8))), b * Vector3(0, 0.07 * sin(_t * 0.9), -_slip))


func _cross() -> void:
	var p := world.player
	_spot.enabled = false
	p.hold(true)
	p.figure.play("pick")
	await get_tree().create_timer(0.3, false).timeout
	p.ride(_seat)
	p.cam.ride_distance = 7.5
	Sound.play("boat_creak", _boat.position)
	Sound.loop("boat_water", 0.6, _boat)
	var from: Transform3D = berths[lies][0]
	# from beside its way, over the white: on the shore a branch would hang in the picture
	var eye := world.view(from * Vector3(-8.5, 2.8, -9.0), from * Vector3(0, 1.2, -1.0))
	var last := world.view(from * Vector3(-8.5, 3.6, -7.0), from * Vector3(0, 0.6, -OUT))
	var ahead := Basis(Vector3.UP, 0.34)     # the white it makes for takes the left of the picture, and the words stand there
	eye.basis = ahead * eye.basis
	last.basis = ahead * last.basis
	p.cam.shot(eye, last, 7.0, 46.0)
	Ui.quiet(true)
	var words: Array[String] = ["inkcloud.fold.1", "inkcloud.fold.2"]
	if not Game.has("story", "inkcloud.fold"):
		Game.note("story", "inkcloud.fold", Vector3.INF, 0)
		Ui.poem(words, 3.0)
	var out := create_tween()
	out.tween_property(self, "_slip", OUT, 6.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	out.parallel().tween_property(world.post, "paper", 1.0, 2.2).set_delay(4.2)
	await out.finished
	lies = goes
	_slip = OUT
	_place()
	from = berths[lies][0]
	p.global_position = _seat.global_position
	p.cam.shot(world.view(from * Vector3(-8.5, 3.6, -10.0), from * Vector3(0, 0.8, -13.0)), world.view(from * Vector3(-8.5, 2.8, -6.0), from * Vector3(0, 1.2, 0)), 6.0, 46.0)
	Sound.play("paper", Vector3.INF, -4.0, 0.8)
	var back := create_tween()
	back.tween_property(self, "_slip", 0.0, 5.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	back.parallel().tween_property(world.post, "paper", 0.0, 2.0)
	await back.finished
	Sound.loop("boat_water", 0.0, _boat)
	var ashore: Vector3 = berths[lies][1]
	p.ride(null)
	p.warp(ashore + Vector3.UP * 0.1, World.toward(from.origin, ashore))
	p.cam.release(1.0)
	Ui.quiet(false)
	p.hold(false)
	landed.emit(lies)


func _exit_tree() -> void:
	Sound.loop("boat_water", 0.0, _boat)
