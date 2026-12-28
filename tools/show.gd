extends Node
## Pictures of single things on a plain floor, four views to a sheet.
##   godot --path . res://tools/show.tscn -- out.png hour thing [thing ...]      several things stand in a row
## A thing is a prop name (props/<name>.res), a prop at a level of detail (pine_0@1), or a script or scene path
## (res://creatures/whale.gd). Options before the first thing:
##   --views=yaw,pitch[,dist];...   degrees; dist 1 fits the thing in the frame        --at=seconds   let it move first
##   --cols=2   --floor=none|sand|grass|water   --gap=1.2   --fov=35   --call=method   run on scripts once they are in the tree

var views := "30,12;120,12;210,18;300,40"
var after := 0.0
var cols := 2
var ground := "grass"
var gap := 1.25
var fov := 35.0
var call_name := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var hour: String = args.pop_front()
	var things: Array = []
	for a: String in args:
		if a.begins_with("--views="): views = a.trim_prefix("--views=")
		elif a.begins_with("--at="): after = float(a.trim_prefix("--at="))
		elif a.begins_with("--cols="): cols = int(a.trim_prefix("--cols="))
		elif a.begins_with("--floor="): ground = a.trim_prefix("--floor=")
		elif a.begins_with("--gap="): gap = float(a.trim_prefix("--gap="))
		elif a.begins_with("--fov="): fov = float(a.trim_prefix("--fov="))
		elif a.begins_with("--call="): call_name = a.trim_prefix("--call=")
		else: things.append(a)
	RenderingServer.render_loop_enabled = false
	World.publish(flat_land())
	var stage := Node3D.new()
	get_tree().root.add_child(stage)
	var sky := Sky3D.new()
	sky.pano = Vector2i(512, 128)
	stage.add_child(sky)
	var post := Post.new()
	stage.add_child(post)
	var look := Hours.make(hour, {haze = Vector4(0.0002, 0, 5, 1)})
	sky.water_level = 0.0 if ground == "water" else -50.0
	sky.set_hour(look)
	post.apply(look)
	RenderingServer.global_shader_parameter_set("g_rock_mix", Vector4(1, 1, 1 if ground == "water" else 0, 1))
	if ground != "none":
		var f := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(400, 400)
		f.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = {grass = Color(0.30, 0.36, 0.20), sand = Color(0.62, 0.55, 0.42), water = Color(0.10, 0.22, 0.27)}[ground]
		sm.roughness = 0.25 if ground == "water" else 1.0
		f.material_override = sm
		f.position.y = -0.02
		stage.add_child(f)
	var box := AABB()
	var x := 0.0
	var made: Array[Node3D] = []
	for t: String in things:
		var n := make(t)
		stage.add_child(n)
		made.append(n)
		if call_name != "" and n.has_method(call_name):
			n.call(call_name)
	for i in 3:
		await get_tree().process_frame
	for n in made:
		var b := bounds(n, n.global_transform.affine_inverse())
		if made.size() > 1:
			n.position.x = x - b.position.x
			b.position += n.position
			x += b.size.x * gap
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < after * 1000.0:
		await get_tree().process_frame
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 4000
	cam.near = 0.02
	stage.add_child(cam)
	cam.make_current()
	var shots: Array[Image] = []
	var mid := box.get_center()
	var size := box.size.length() * 0.5
	for v: String in views.split(";"):
		var q := v.split(",")
		var yaw := deg_to_rad(float(q[0]))
		var pitch := deg_to_rad(float(q[1]))
		var dist := size / sin(deg_to_rad(fov) * 0.5) * (float(q[2]) if q.size() > 2 else 1.0) * 0.86
		var eye := mid + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
		if ground != "none":
			eye.y = maxf(eye.y, 0.15)
		cam.look_at_from_position(eye, mid)
		sky.follow(eye)
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_tree().root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		img.convert(Image.FORMAT_RGB8)
		shots.append(img)
	var w := shots[0].get_width()
	var h := shots[0].get_height()
	var rows := ceili(float(shots.size()) / cols)
	var sheet := Image.create(w * mini(cols, shots.size()), h * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
	sheet.save_png(out)
	print("%s  size %.2v" % [out, box.size])
	get_tree().quit()


static func make(t: String) -> Node3D:
	if t.begins_with("res://"):
		var r = load(t)
		return r.instantiate() if r is PackedScene else r.new()
	var level := 0
	if "@" in t:
		level = int(t.get_slice("@", 1))
		t = t.get_slice("@", 0)
	var m := MeshInstance3D.new()
	m.mesh = Mats.dress(PropData.of(t), level)
	return m


static func bounds(n: Node, inv: Transform3D) -> AABB:
	var b := AABB()
	if n is VisualInstance3D and n.visible and not n is Light3D and not n is GPUParticles3D:
		b = inv * n.global_transform * n.get_aabb()
	for c in n.get_children():
		var q := bounds(c, inv)
		if q.size != Vector3.ZERO:
			b = q if b.size == Vector3.ZERO else b.merge(q)
	return b


static func flat_land() -> LandData:
	var d := LandData.new()
	d.span = 512
	d.size = 17
	d.low = -1.0
	d.high = 1.0
	d.height = Image.create(17, 17, false, Image.FORMAT_R16)
	d.height.fill(Color(0.5, 0, 0))
	d.mask = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	d.mask.fill(Color(0, 0.5, 0, 1))
	return d
