extends Node
## Does the sky show through the rock? The land is drawn in squares, each as finely as it is near, and where a wall crosses from one into the
## next the two do not fit to a hair. What hangs from the rim of each has to hide that: land_skirt() in shaders/lib/land.gdshaderinc. This
## stands before steep places on those borders, draws nothing but the ground in front of magenta, and looks for magenta inside the ground.
##   RES=640x360 tools/dev.sh run --fixed-fps 60 res://tests/gaps.tscn -- inkcloud [how many places] [folder for the pictures with a gap]
## Exit code 1 when there is one.

const Snap := preload("res://tools/snap.gd")
const LEAST := 3                      ## points that hang together: fewer are nobody's trouble
const LAND := 1 << 18                 ## the layer the squares of land are put on: trees and grass are no nodes either, and between leaves there is sky

var world: World
var cam: Camera3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var most := int(a[1]) if a.size() > 1 else 40
	OS.set_environment("WBW_STAY", "1")
	Keys.bot = true
	Snap.blind(get_tree())
	Game.as_if(a[0])
	var main := Main.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	await main.open(a[0])
	world = main.world
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n is GeometryInstance3D or n is CanvasLayer or n is Light3D:
			n.visible = false
	for square: RID in world.terrain._rids:
		RenderingServer.instance_set_layer_mask(square, LAND)
	Ui.visible = false
	get_tree().paused = true
	world.sky.env.background_color = Color(4.0, 0.0, 4.0)
	world.sky.env.glow_enabled = false
	cam = Camera3D.new()
	cam.far = 3000.0
	cam.near = 0.08
	cam.fov = 50.0
	cam.cull_mask = LAND
	world.add_child(cam)
	cam.make_current()
	var looked := 0
	var bad := 0
	for p: Vector3 in _steep():
		if looked >= most:
			break
		if not _stand_before(p):
			continue
		var img: Image = await Snap.take(get_tree(), 2)
		var gap := _inside(img)
		if gap.z >= LEAST:
			bad += 1
			print("  a gap of %d points at %d, %d of picture %d: seen from %.1v towards %.1v" % [gap.z, gap.x, gap.y, looked, cam.global_position, p])
			if a.size() > 2:
				img.save_png(a[2].path_join("%s_%02d.png" % [a[0], looked]))
		looked += 1
	print("%s: %d places looked at, %d with a gap" % [a[0], looked, bad])
	Main.leave(get_tree(), 0 if bad == 0 and looked > 0 else 1)


## Places on the borders between two squares where the ground is a wall, well apart and always the same ones.
func _steep() -> Array[Vector3]:
	var land := world.land
	var side := land.span / ((land.size - 1) / Terrain.SAMPLES)
	var edge := land.span * 0.5 - 60.0
	var found: Array[Vector3] = []
	for line in range(int(-edge / side), int(edge / side) + 1):
		var t := -edge
		while t < edge:
			for q: Vector2 in [Vector2(line * side, t), Vector2(t, line * side)]:
				var p := land.ground(q.x, q.y)
				if land.normal_at(q.x, q.y).y < 0.5 and p.y > world.water_at(p) + 3.0:
					found.append(p)
			t += 3.0
	seed(5)
	found.shuffle()
	var out: Array[Vector3] = []
	for p in found:
		if not out.any(func(o: Vector3) -> bool: return o.distance_to(p) < 9.0):
			out.append(p)
	return out


## The eye some way before the wall and to one side of it. False where other ground is in the way, and where no traveller ever gets: from behind
## and below, the rim of a world is as open as any stage.
func _stand_before(p: Vector3) -> bool:
	var land := world.land
	var n := land.normal_at(p.x, p.z, 3.0)
	var away := Vector3(n.x, 0.0, n.z).normalized()
	var far := randf_range(20.0, 46.0)
	var eye := p + away * far + away.cross(Vector3.UP) * far * randf_range(-0.9, 0.9)
	eye.y = maxf(p.y + randf_range(-3.0, 6.0), land.y_at(eye.x, eye.z) + 1.7)
	if Vector2(eye.x, eye.z).length() > world.edge + world.thick:
		return false
	for i in range(1, 9):
		var m := eye.lerp(p + away * 2.0, i / 9.0)
		if land.y_at(m.x, m.z) > m.y:
			return false
	cam.look_at_from_position(eye, p)
	world.terrain.follow(eye)
	RenderingServer.global_shader_parameter_set("g_eye", eye)
	return true


## The largest spot of magenta that does not hang together with the sky and where there ought to be rock: where it is and how many such
## points it has. (Under an arch and between two peaks there is sky as well, and rightly.)
func _inside(img: Image) -> Vector3i:
	var w := img.get_width()
	var h := img.get_height()
	var raw := img.get_data()
	var open := PackedByteArray()
	open.resize(w * h)
	for i in w * h:
		open[i] = 1 if mini(raw[i * 3], raw[i * 3 + 2]) > raw[i * 3 + 1] + 60 else 0
	var per := cam.get_viewport().get_visible_rect().size / Vector2(w, h)
	var best := Vector3i.ZERO
	for start in w * h:
		if open[start] == 0:
			continue
		var todo := PackedInt32Array([start])
		open[start] = 0
		var many := 0
		while not todo.is_empty():
			var k := todo[-1]
			todo.resize(todo.size() - 1)
			if start >= w and _rock(Vector2(k % w, k / w) * per):
				many += 1
			var x := k % w
			for q in [k - w, k + w, k - 1 if x > 0 else -1, k + 1 if x < w - 1 else -1]:
				if q >= 0 and q < w * h and open[q] == 1:
					open[q] = 0
					todo.append(q)
		if many > best.z:                       # what begins in the topmost row is the sky
			best = Vector3i(start % w, start / w, many)
	return best


## Does the line of sight through this point of the picture pass through the ground, well below its surface?
func _rock(at: Vector2) -> bool:
	var from := cam.project_ray_origin(at)
	var to := cam.project_ray_normal(at)
	var d := 2.0
	while d < 160.0:
		var q := from + to * d
		if world.land.y_at(q.x, q.z) > q.y + 3.0:
			return true
		d += 0.5
	return false
