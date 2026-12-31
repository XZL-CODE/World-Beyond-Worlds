class_name Peak
extends Node3D
## A high place worth the climb: a heap of stones and a pole with a pennant that can be seen from far below. It is pale until somebody has
## stood there; from then on it flies the traveller's own colour, golden threads and all. Its name is text "<world>.peak.<id>", and
## "….line" is what one thinks up there.

const NEAR := 2.6                     ## metres from the pole within which one is there
const LONG := 4.4                     ## of the pennant, and how broad it is
const WIDE := 0.9
const FOOT := Vector3(0.17, 0.0, -0.13)      ## where the pole goes into the stones, see tools/bake/cairn.py
const MOVES := 240.0                  ## metres from the eye within which it stirs; further away it only hangs in the wind
const WIND := Vector3(0.96, 0.0, 0.28)      ## where it blows to, as in shaders/lib/solid.gdshaderinc
## the pennant before anybody has come: what stands out against each sky, brighter than white where the light is poor
const PALE := {isles = Color(1.25, 1.18, 1.02), celadon = Color(1.25, 1.18, 1.02), sandfall = Color("3f5f96"), clockmoon = Color(1.8, 1.7, 1.5), inkcloud = Color("33353b"), candlestar = Color(1.2, 1.3, 1.4)}
const OURS := Color("c8321e")
const LIGHT := Color(1.0, 0.86, 0.62)

var id := ""
var world: World
var size := 1.0                       ## of pole and pennant: what stands very high has to be larger to be seen
var found := false

var _flag: Scarf
var _tie := Vector3.ZERO
var _call: MeshInstance3D
var _time := 0.0


func _init(peak_id := "", size_ := 1.0) -> void:
	id = peak_id
	size = size_
	name = "Peak_" + peak_id


func _ready() -> void:
	var stones := Prop.make("cairn_ink" if world.id == "inkcloud" else "cairn")
	stones.scale = Vector3(lerpf(1.0, size, 0.5), size, lerpf(1.0, size, 0.5))
	add_child(stones)
	_tie = stones.at("tie").origin
	found = Game.has("peak", id)
	_flag = Scarf.new(LONG * size, WIDE * size, OURS.to_rgba32() >> 8, float(hash(id) % 60) * 0.1)
	add_child(_flag)
	_dye(1.0 if found else 0.0)
	if found:
		_flag.threads = Game.threads()
	for i in 30:                       # let it unfold
		_blow(Scarf.STEP * 4.0)
	if not found:
		_call = Fx.column(LIGHT, 0.5 * size, 34.0 * size)
		_call.position = to_local(_tie)
		_call.set_instance_shader_parameter("i_on", 0.32)
		_call.layers = World.GUIDE
		add_child(_call)
	set_physics_process(not found)


## Something somebody left up here: so far to the right of the stones and behind them, on whatever ground is there. up: metres above it.
func with(prop: String, right: float, back: float, yaw := 0.0, scaled := 1.0, up := 0.0) -> void:
	if not world.is_raised:
		await world.raised
	var at := global_transform * Vector3(right, 0, back)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0, 3))
	var p := Prop.make(prop, false)
	p.position = to_local((hit.position if hit else at) + Vector3.UP * up)
	p.rotation.y = yaw
	p.scale = Vector3.ONE * scaled
	add_child(p)


## Something that hangs from the pole, so high up.
func hang(prop: String, high: float, scaled := 1.0) -> void:
	var p := Prop.make(prop, false)
	p.position = FOOT.lerp(to_local(_tie), high / to_local(_tie).y) + Vector3(0.14, 0.0, 0.0)
	p.scale = Vector3.ONE * scaled
	add_child(p)


func _dye(k: float) -> void:
	_flag.dye((PALE[world.id] as Color).lerp(OURS, k))


## One step of the cloth. It is laid out as a scarf is, but its broad side stands upright and nobody wears it.
func _blow(delta: float) -> void:
	_time += delta
	var way := WIND.rotated(Vector3.UP, 0.22 * sin(_time * 0.31) + 0.10 * sin(_time * 0.83))
	var hard := 8.5 + 2.2 * sin(_time * 0.47) + 1.4 * sin(_time * 1.27)
	var across := Basis(way, Vector3.UP.cross(way), Vector3.UP)
	_flag.pull(_tie, way, Vector3.UP, way * hard, Transform3D(across, _tie - across.y * 90.0), 1.0, -INF, delta)


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_squared_to(_tie) < MOVES * MOVES:
		_blow(delta)


func _physics_process(_delta: float) -> void:
	var who := world.player if world else null
	if who == null or who.held or not who.is_on_floor():
		return
	var d := who.global_position - global_position
	if absf(d.y) < 2.0 and Vector2(d.x, d.z).length() < NEAR:
		_reach()


## Somebody is up here for the first time: a ring of light, the name of the place, and the pennant takes the colour of whoever came.
func _reach() -> void:
	found = true
	set_physics_process(false)
	Sound.play("ring_all", global_position)
	Fx.ring(global_position, 9.0, LIGHT, 2.4)
	Fx.burst("light", _tie, {size = 1.6})
	Fx.fade(_call, 0.9, 0.8)
	var t := create_tween()
	t.tween_method(_dye, 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_flag, "threads", float(Game.threads()), 2.6)
	var key := "%s.peak.%s" % [world.id, id]
	Ui.place(key, key + ".line")
	await get_tree().create_timer(1.2, false).timeout
	Game.note("peak", id, global_position + Vector3.UP)
	await get_tree().create_timer(3.0, false).timeout
	Fx.fade(_call, 0.0, 4.0).finished.connect(_call.queue_free)
