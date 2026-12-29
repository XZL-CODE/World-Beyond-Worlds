extends Passer
## Weiniang of Celadon rows past with her ferry, out on the lake on which this world floats.

const STROKE := 8.5                   ## seconds
const GLANCE := Vector2(400, 950)     ## where on her way she looks at the glass: she stands far behind the middle of the boat

var _oar: Sculler
var _oar_image := Node3D.new()
var _who: Figure
var _bodies: Array[MeshInstance3D] = []
var _stroke := 0.0
var _late := 1.0


func _init(w: World, lake: float) -> void:
	super(w)
	level = lake
	water = true
	free = Vector2(55, 290)               # further north lies the jetty
	front = 800.0
	patience = 40.0
	first = 12.0


## Not in the middle of the first lessons: a newcomer has the shadows at the well to think of, and then the umbrella.
func _may_come() -> bool:
	return super() and Game.can("glide")


func build() -> void:
	var boat := PropData.of("ferry")
	var oar := PropData.of("ferry_oar").levels[0]
	_who = person(Sculler.LOOK)
	for on: Node3D in [giant, image]:
		shape(boat.levels[0], on, 3.0)
		_bodies.append(body(_who, on))
	var drawn := Node3D.new()
	shape(oar, drawn)
	_oar = Sculler.new(boat, drawn)
	giant.add_child(_oar)
	image.add_child(_oar_image)
	shape(oar, _oar_image)
	lamp(boat.marks.lantern.origin, giant)


func pose(delta: float) -> void:
	var was := _stroke
	_stroke = fposmod(_stroke + delta / STROKE, 1.0)
	var her := _oar.go(_stroke)
	var t := place()
	giant.transform = Transform3D(t.basis * Basis.from_euler(Vector3(0.005, 0.010, 0.016) * _oar.push), t.origin + Vector3.UP * sin(at * 0.011) * 3.0)
	image.transform = mirrored(giant.transform)
	_oar_image.transform = _oar.transform
	for b in _bodies:
		b.transform = her
	_late += delta
	if _late > 0.04:
		# for a moment she looks over: is that a speck of light in the float?
		var eye := get_viewport().get_camera_3d()
		var sees := at > GLANCE.x and at < GLANCE.y and eye != null
		_who.gaze = _who.global_transform * ((giant.transform * her).affine_inverse() * eye.global_position) if sees else Vector3.INF
		_who.holds.assign(_oar.grips(her))
		_who.lean = Vector2(_oar.push * 0.5, 0.25)
		_who.advance(minf(_late, 0.1) * 0.35)
		_late = 0.0
	if _stroke < was:
		Sound.play("giant_oar", giant.position)
