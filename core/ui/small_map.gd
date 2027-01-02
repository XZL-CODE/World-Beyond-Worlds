class_name SmallMap
extends Control
## The small map in a corner of the picture: the land around the traveller, where the goal lies and the way there.
## Corner, size and whether it turns are preferences.

const WIDE := {s = 92.0, m = 122.0, l = 160.0}      ## from the middle to the ring, in points
const METRES := 1.15                  ## of land for each of these points
const TURNING := 0.16                 ## seconds after which the land has caught up with the eyes

var radius := 122.0

var _sheet: ColorRect
var _over: Control
var _mat: ShaderMaterial
var _of := 0                          ## the world it shows
var _turn := 0.0
var _signs: Array[Dictionary] = []
var _wait := 0.0
var _goal := Vector3.INF
var _way := PackedVector3Array()


func _init() -> void:
	name = "SmallMap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_sheet = ColorRect.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sheet)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	visible = false


## Is there one now? Not before the first lamp burns: the first minutes need no map.
static func wanted() -> bool:
	return Save.prefs.small_map != "off" and is_instance_valid(World.current) and World.current.player != null and World.current.land != null \
			and not Game.homing and (Game.world != "isles" or Game.cycle > 1 or Game.count("lamp", "isles") > 0)


## Into its corner. over: how much of the top is taken at the left and at the right.
func lay(screen: Vector2, edge: float, over: Vector2) -> void:
	radius = WIDE[Save.prefs.small_map_size]
	size = Vector2.ONE * radius * 2.0
	var corner: String = Save.prefs.small_map
	position = Vector2(edge if corner.ends_with("l") else screen.x - edge - size.x,
			(over.x if corner.ends_with("l") else over.y) if corner.begins_with("t") else screen.y - edge - size.y)
	_sheet.size = size / Chart.RIM
	_sheet.position = (size - _sheet.size) * 0.5
	_over.size = size
	_of = 0


func _process(delta: float) -> void:
	visible = wanted()
	if not visible:
		return
	var w := World.current
	if _of != w.get_instance_id():
		_of = w.get_instance_id()
		_mat = Chart.land(w, _sheet.size.x, _reach())
		_mat.set_shader_parameter("u_loose", 1.0)
		_sheet.material = _mat
		_wait = 0.0
		_turn = _north(w)
	var p := w.player.get_global_transform_interpolated().origin
	_turn = lerp_angle(_turn, _north(w), 1.0 - exp(-delta / TURNING))
	_mat.set_shader_parameter("u_middle", Vector2(p.x, p.z))
	_mat.set_shader_parameter("u_turn", _turn)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.3
		_signs = Chart.signs(w)
		_way = w.road.way()
		var g := w.current_goal()
		_goal = w.goal_place(g) if not g.is_empty() else Vector3.INF
	_over.queue_redraw()


func _north(w: World) -> float:
	return 0.0 if Save.prefs.small_map_north else w.player.cam.yaw


func _reach() -> float:
	return radius * METRES * (1.0 if Game.mote.is_empty() else 0.45)


## Where on the small map something lies.
func _on(at: Vector3, me: Vector3) -> Vector2:
	return size * 0.5 + (Vector2(at.x - me.x, at.z - me.z) / _reach() * radius).rotated(_turn)


func _draw_over() -> void:
	var w := World.current
	if not is_instance_valid(w) or w.player == null:
		return
	var me := w.player.get_global_transform_interpolated().origin
	var middle := size * 0.5
	var rim := radius * 0.93
	var pts := PackedVector2Array()
	for p in _way:
		pts.append(_on(p, me))
	Chart.way(_over, pts, middle, rim, 0.8)
	for s in _signs:
		var p := _on(s.at, me)
		if p.distance_to(middle) < rim - 5.0 and not (s.kind == "folk" and s.on):
			Chart.sign(_over, s.kind, p, s.on, 0.72)
	var m := w.road.marks()
	for i in m.size():
		var p := _on(Road.spot(m[i]), me)
		if p.distance_to(middle) < rim:
			Chart.mark(_over, p, i + 1, 0.7)
	var at := _goal
	if at.is_finite():
		var p := _on(at, me)
		if p.distance_to(middle) < rim:
			if m.is_empty():
				Chart.sign(_over, "goal", p, true, 0.85)
		else:
			# beyond the rim: which way it lies
			var out := (p - middle).normalized()
			var tip := middle + out * (radius + 3.0)
			var side := out.orthogonal()
			var head := PackedVector2Array([tip + out * 6.0, tip - out * 9.0 + side * 9.0, tip - out * 9.0 - side * 9.0])
			Ink.stroke(_over, head + PackedVector2Array([head[0]]), 4.0, Ink.PAPER)
			Ink.fill(_over, head, Ink.SEAL)
	var a := w.player.global_rotation.y
	var sight := w.player.cam.yaw
	Chart.traveller(_over, middle, Vector2(-sin(a), -cos(a)).rotated(_turn), Vector2(-sin(sight), -cos(sight)).rotated(_turn), radius * 0.5, 0.62)
	Chart.winds(_over, middle, radius - 15.0, _turn, 15, Ink.INK)
