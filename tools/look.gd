extends Node
## Takes still pictures of a world's land and light without starting the game.
##   godot --path . res://tools/look.tscn -- isles out_dir "name;hour;ex,ey,ez;tx,ty,tz;fov" ...
## A y written as +2 means two metres above the ground there.

var world: Node3D
var sky: Sky3D
var post: Post
var terrain: Terrain
var cam: Camera3D
var land: LandData
var out := ""
var shots: Array = []


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[1]
	shots = Array(a.slice(2))
	_run.call_deferred(a[0])


func _point(s: String) -> Vector3:
	var p := s.split(",")
	var v := Vector3(float(p[0]), float(p[1]), float(p[2]))
	if p[1].begins_with("+"):
		v.y += maxf(land.y_at(v.x, v.z), 0.0)
	return v


func _run(name: String) -> void:
	var t0 := Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = false
	land = load("res://worlds/%s/land.res" % name)
	land.unpack()
	print("unpack ", Time.get_ticks_msec() - t0)
	World.publish(land)
	world = Node3D.new()
	get_tree().root.add_child(world)
	sky = Sky3D.new()
	sky.pano = Vector2i(1024, 256)
	world.add_child(sky)
	post = Post.new()
	world.add_child(post)
	terrain = Terrain.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	terrain.setup(land, m, false)
	world.add_child(terrain)
	world.add_child(Sea.new(land))
	var sc := Scatter.new()
	world.add_child(sc)
	if name == "isles":
		sc.add(land, "pine", ["pine_0", "pine_1", "pine_2", "pine_3", "pine_4"])
		sc.add(land, "bush", ["bush_0", "bush_1", "bush_2"], 260.0)
		sc.add(land, "cliff", ["crag_0", "crag_1", "crag_2", "crag_3", "crag_4", "crag_5"])
		sc.add(land, "boulder", ["boulder_0", "boulder_1", "boulder_2", "boulder_3", "boulder_4", "boulder_5"], 400.0)
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.1
	world.add_child(cam)
	cam.make_current()
	print("built ", Time.get_ticks_msec() - t0)
	for s: String in shots:
		var q := s.split(";")
		sky.set_hour(Hours.make(q[1]))
		sky.refresh_shade()
		var eye := _point(q[2])
		cam.look_at_from_position(eye, _point(q[3]))
		cam.fov = float(q[4]) if q.size() > 4 else 50.0
		sky.follow(eye)
		terrain.follow(eye)
		post.apply(sky.now)
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_tree().root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join(q[0] + ".png"))
		print(q[0], " ", Time.get_ticks_msec() - t0)
	get_tree().quit()
