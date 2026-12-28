extends Node
## Plays the real game from a list of orders and takes pictures: for trying things out and for checking them.
##   godot --path . --fixed-fps 60 res://tools/play.tscn -- outdir world "order" "order" ...
## Orders:
##   at:x,z  or  at:x,y,z  or  at:place        stand there                 yaw:deg   pitch:deg    turn body and camera (0 looks to -z, 90 to -x)
##   face:x,y,z  or  face:place                turn towards it
##   go:x,z[,secs]  or  go:place[,secs]        walk there by itself (gives up after secs, default 20)
##   walk:right,forward,secs                   hands on the keys           run:right,forward,secs
##   tap:action   hold:action,secs   press:action   release:action
##   wait:secs    shot:name    hour:name    learn:glide    level:5    note:lamp,first
##   cam:ex,ey,ez,tx,ty,tz[,fov]               a camera of its own (y as +2 means above the ground); cam:  gives it back
##   do:expression    say:expression           run or print a GDScript expression; world, player, game, ui, main, tree are known
##   title                                     open the title instead of a world (first order only)
## The traveller has what the worlds before this one give: abilities, about six levels each.
## Between pictures nothing is drawn, so time passes quickly.

const Snap := preload("res://tools/snap.gd")

var out := ""
var main: Main
var free_cam: Camera3D
var clock := 0.0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	a.erase("--stay")
	out = a.pop_front()
	var id: String = a.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	Snap.blind(get_tree())
	Keys.bot = true
	Game.as_if(id if id in Game.WORLDS else "isles")
	main = Main.new()
	main.name = "Main"
	OS.set_environment("WBW_STAY", "1")
	get_tree().root.add_child(main)
	if a.size() and a[0] == "title":
		a.pop_front()
		await main.title()
	else:
		await main.open(id)
	print("%s is up after %.0f s" % [id, Time.get_ticks_msec() / 1000.0])
	await step(0.3)
	for o: String in a:
		var k := o.get_slice(":", 0)
		var v := o.substr(k.length() + 1)
		await order(k, v)
	if OS.has_environment("WBW_TICK"):
		for m: String in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
			print("pipelines made for %s: %d" % [m.to_lower(), Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", "PIPELINE_COMPILATIONS_" + m))])
	get_tree().quit()


func step(secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	clock += secs


func spot(v: String) -> Vector3:
	var w := main.world
	if w.land.places.has(v):
		return w.place(v)
	var p := v.split(",")
	if p.size() == 2:
		return w.at(float(p[0]), float(p[1]))
	var y := float(p[1])
	if p[1].begins_with("+"):
		y += maxf(w.land.y_at(float(p[0]), float(p[2])), 0.0)
	return Vector3(float(p[0]), y, float(p[2]))


func order(k: String, v: String) -> void:
	var p := main.player
	match k:
		"at":
			p.warp(spot(v) + Vector3.UP * 0.1, p.rotation.y)
			await step(0.4)
		"yaw":
			p.rotation.y = deg_to_rad(float(v))
			p.cam.yaw = p.rotation.y
			p.cam.settle()
		"pitch":
			p.cam.pitch = deg_to_rad(float(v))
			p.cam.settle()
		"face":
			var d := spot(v) - p.global_position
			p.rotation.y = atan2(-d.x, -d.z)
			p.cam.yaw = p.rotation.y
			p.cam.settle()
		"go":
			var bits := v.split(",")
			var secs := 20.0
			if main.world.land.places.has(bits[0]):
				secs = float(bits[1]) if bits.size() > 1 else 20.0
				await go(main.world.place(bits[0]), secs)
			else:
				secs = float(bits[2]) if bits.size() > 2 else 20.0
				await go(main.world.at(float(bits[0]), float(bits[1])), secs)
		"walk", "run":
			var n := v.split(",")
			if k == "run":
				Input.action_press("sprint")
			Keys.bot_move = Vector2(float(n[0]), float(n[1]))
			await step(float(n[2]))
			Keys.bot_move = Vector2.ZERO
			Input.action_release("sprint")
		"tap":
			Input.action_press(v)
			await step(0.05)
			Input.action_release(v)
			await step(0.05)
		"hold":
			Input.action_press(v.get_slice(",", 0))
			await step(float(v.get_slice(",", 1)))
			Input.action_release(v.get_slice(",", 0))
		"press": Input.action_press(v)
		"release": Input.action_release(v)
		"wait": await step(float(v))
		"shot": await shot(v)
		"hour":
			main.world.sky.set_hour(main.world.hour(v))
			main.world.sky.refresh_shade()
		"learn": Game.learn(v)
		"level":
			while Game.level < int(v):
				Game.gain(Game.need())
		"note": Game.note(v.get_slice(",", 0), v.get_slice(",", 1))
		"cam":
			if v == "":
				if free_cam:
					free_cam.queue_free()
					free_cam = null
				p.cam.make_current()
			else:
				var n := v.split(",")
				if free_cam == null:
					free_cam = Camera3D.new()
					free_cam.far = 4000
					main.world.add_child(free_cam)
				free_cam.look_at_from_position(spot(",".join(n.slice(0, 3))), spot(",".join(n.slice(3, 6))))
				free_cam.fov = float(n[6]) if n.size() > 6 else 50.0
				free_cam.make_current()
		"do", "say":
			var e := Expression.new()
			var err := e.parse(v, ["world", "player", "game", "ui", "main", "tree"])
			if err != OK:
				print("cannot read: ", v, "  ", e.get_error_text())
				return
			var r: Variant = e.execute([main.world, p, Game, Ui, main, get_tree()], main.world)
			if k == "say":
				print(v, " = ", r)
			await step(0.05)
		_: print("unknown order ", k)


func go(to: Vector3, secs: float) -> void:
	var p := main.player
	var t := 0.0
	while t < secs:
		var d := to - p.global_position
		d.y = 0.0
		if d.length() < 0.8:
			break
		var want := atan2(-d.x, -d.z)
		p.cam.yaw = lerp_angle(p.cam.yaw, want, 0.2)
		Keys.bot_move = Vector2(0, 1)
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	Keys.bot_move = Vector2.ZERO
	var left := Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()
	print("go: %.1f s, %.1f m left, at %.1v" % [t, left, p.global_position])


func shot(shot_name: String) -> void:
	var t := Time.get_ticks_msec()
	var img: Image = await Snap.take(get_tree(), 3)
	img.save_png(out.path_join(shot_name + ".png"))
	print("shot %s at %.1f s of play; drawing it took %.1f s, %.0f s since the start" % [shot_name, clock, (Time.get_ticks_msec() - t) / 1000.0, Time.get_ticks_msec() / 1000.0])
