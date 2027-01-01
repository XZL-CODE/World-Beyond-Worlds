extends Node
## Plays the real game from a list of orders and takes pictures: for trying things out and for checking them.
##   godot --path . --fixed-fps 60 res://tools/play.tscn -- outdir world "order" "order" ...
## Orders:
##   at:x,z  or  at:x,y,z  or  at:place        stand there                 yaw:deg   pitch:deg    turn body and camera (0 looks to -z, 90 to -x)
##   face:x,y,z  or  face:place                turn towards it
##   go:x,z[,secs]  or  go:place[,secs]        walk there by itself (gives up after secs, default 20)
##   walk:right,forward,secs                   hands on the keys           run:right,forward,secs
##   tap:action   hold:action,secs   press:action   release:action
##   wait:secs    ready (until a journey is over)    shot:name    hour:name    learn:glide    level:5    note:lamp,first
##   cam:ex,ey,ez,tx,ty,tz[,fov]               a camera of its own (y as +2 means above the ground); cam:  gives it back
##   beside:right,up,back[,fov]                that camera, so many metres from the traveller, whom it looks at
##   to:ex,ey,ez,tx,ty,tz,fov,secs             that camera sets off for there and gets there in so many seconds: for a film
##   round:name[,up]                           all round from the traveller's eyes, or so many metres above the feet: six pictures in one,
##                                             without words, with the levels of detail a MacBook draws: for finding what looks wrong far away
##   rounds:vistas  (or beacons, lamps, peaks) the same from every one of them
##   film:name,secs[,fps]                      that many seconds from now on as <name>.mp4 (use a small RES; needs ffmpeg)
##   cost:name                                 how many triangles and draw calls this view takes on a MacBook's screen
##   survey                                    the same from every lamp, beacon and vista, both ways (use a small RES)
##   pace:name                                 milliseconds everything but the drawing takes for one picture here (run it with --headless)
##   tour[:secs]                               a picture from every lamp, beacon and vista, both ways, and how long drawing takes there
##   late                                      looks about from every lamp, beacon and vista, and tells what programs the graphics chip is asked
##   late:name                                 for only when it sees them; or only from here. With WBW_KILN=1, as in a game that starts, none may be
##   speed:name[,secs]                         how long pictures take on this machine, drawn for real one after the other (5 s without a number)
##   fit                                       full screen from now on; has the game find the picture size for this machine, as it does for a
##                                             player, and tells which
##   do:expression    say:expression           run or print a GDScript expression; world, player, game, ui, main, tree are known
##   title                                     open the title instead of a world (first order only)
## The traveller has what the worlds before this one give: abilities, about six levels each.
## Between pictures nothing is drawn, so time passes quickly.
## WBW_HANDS=1 in the environment: the game believes that a person is playing, and plays the opening of World 1, too.

const Snap := preload("res://tools/snap.gd")

var out := ""
var main: Main
var free_cam: Camera3D
var clock := 0.0
var _eye := Vector3.ZERO              ## where that camera is and what it looks at
var _seen := Vector3.ZERO
var _had := 0                         ## programs of the graphics chip that have been asked for so far


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := Array(OS.get_cmdline_user_args())
	a.erase("--stay")
	out = a.pop_front()
	var id: String = a.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	Snap.blind(get_tree())
	Keys.bot = not OS.has_environment("WBW_HANDS")
	Game.as_if(id if id in Game.WORLDS else "isles")
	main = Main.new()
	main.name = "Main"
	OS.set_environment("WBW_STAY", "1")
	get_tree().root.add_child(main)
	if not Kiln.cold():
		_draw_for_real(true)                    # it needs pictures to work
	if a.size() and a[0] == "title":
		a.pop_front()
		await main.title()
	else:
		await main.open(id)
	if not Kiln.cold():
		_draw_for_real(false)
	_had = _programs()
	print("%s is up after %.0f s" % [id, Time.get_ticks_msec() / 1000.0])
	await step(0.3)
	for o: String in a:
		var k := o.get_slice(":", 0)
		var v := o.substr(k.length() + 1)
		await order(k, v)
	if OS.has_environment("WBW_TICK"):
		for m: String in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
			print("pipelines made for %s: %d" % [m.to_lower(), Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", "PIPELINE_COMPILATIONS_" + m))])
	Main.leave(get_tree())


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
			feet(Vector2(float(n[0]), float(n[1])))
			await step(float(n[2]))
			feet(Vector2.ZERO)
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
		"ready":
			await step(0.2)
			while main.travelling or main.player == null:
				await get_tree().process_frame
			await step(0.5)
		"shot": await shot(v)
		"round": await all_round(v.get_slice(",", 0), float(v.get_slice(",", 1)) if v.contains(",") else 1.9)
		"rounds":
			var of: Dictionary = main.world.get(v)
			for id: String in of:
				_beside(of[id].global_position, 0)
				await step(1.0)
				await all_round("%s_%s" % [v.trim_suffix("s"), id], 1.9)
		"film": await film(v.get_slice(",", 0), float(v.get_slice(",", 1)), int(v.get_slice(",", 2)) if v.count(",") > 1 else 15)
		"cost": print(_told(v, await cost()))
		"survey": await survey()
		"tour": await tour(float(v) if v else 1.5)
		"late": await late(v)
		"pace": await pace(v)
		"speed": await speed(v.get_slice(",", 0), float(v.get_slice(",", 1)) if v.contains(",") else 5.0)
		"fit": await fit()
		"hour":
			main.world.sky.set_hour(main.world.hour(v))
			main.world.sky.refresh_shade()
		"learn": Game.learn(v)
		"level":
			while Game.level < int(v):
				Game.gain(ceili((Game.need() - Game.light) / Game.worth()))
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
				_eye = spot(",".join(n.slice(0, 3)))
				_seen = spot(",".join(n.slice(3, 6)))
				free_cam.look_at_from_position(_eye, _seen)
				free_cam.fov = float(n[6]) if n.size() > 6 else 50.0
				free_cam.make_current()
		"beside":
			var n := v.split(",")
			var t := p.global_transform
			var eye := t * Vector3(float(n[0]), float(n[1]), float(n[2]))
			var seen := t * Vector3(0, 0.75, 0)
			if n.size() > 3:
				await order("cam", "%f,%f,%f,%f,%f,%f,%s" % [eye.x, eye.y, eye.z, seen.x, seen.y, seen.z, n[3]])
			else:
				await order("cam", "%f,%f,%f,%f,%f,%f" % [eye.x, eye.y, eye.z, seen.x, seen.y, seen.z])
		"to":
			var n := v.split(",")
			var from := [_eye, _seen, free_cam.fov]
			var til := [spot(",".join(n.slice(0, 3))), spot(",".join(n.slice(3, 6))), float(n[6])]
			var t := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			t.tween_method(func(way: float) -> void:
				_eye = from[0].lerp(til[0], way)
				_seen = from[1].lerp(til[1], way)
				free_cam.look_at_from_position(_eye, _seen)
				free_cam.fov = lerpf(from[2], til[2], way), 0.0, 1.0, float(n[7])).set_trans(Tween.TRANS_SINE)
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
		feet(Vector2(0, 1))
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	feet(Vector2.ZERO)
	var left := Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()
	print("go: %.1f s, %.1f m left, at %.1v" % [t, left, p.global_position])


func shot(shot_name: String) -> void:
	var t := Time.get_ticks_msec()
	var img: Image = await Snap.take(get_tree(), 3)
	img.save_png(out.path_join(shot_name + ".png"))
	await get_tree().process_frame         # a key pressed after the drawing of a frame would be missed by everybody
	print("shot %s at %.1f s of play; drawing it took %.1f s, %.0f s since the start" % [shot_name, clock, (Time.get_ticks_msec() - t) / 1000.0, Time.get_ticks_msec() / 1000.0])


## The first picture looks to -z, the next ones each a sixth further to the right.
func all_round(shot_name: String, up: float) -> void:
	var w := get_window()
	var lod := w.mesh_lod_threshold
	var was := w.get_camera_3d()
	var c := Camera3D.new()
	c.far = 4000.0
	c.fov = 38.0
	main.world.add_child(c)
	c.global_position = main.player.global_position + Vector3.UP * up
	c.make_current()
	w.mesh_lod_threshold = w.size.x / 1833.0
	Ui.visible = false
	var all: Image = null
	for i in 6:
		c.rotation = Vector3(deg_to_rad(5.0), -TAU / 6.0 * i, 0.0)
		await step(0.05)
		var one: Image = await Snap.take(get_tree(), 3)
		if all == null:
			all = Image.create(one.get_width() * 2, one.get_height() * 3, false, one.get_format())
		all.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(i % 2, i / 2) * one.get_size())
	all.save_jpg(out.path_join(shot_name + ".jpg"), 0.9)
	print("round %s from %.1v" % [shot_name, c.global_position])
	Ui.visible = true
	w.mesh_lod_threshold = lod
	was.make_current()
	c.queue_free()


## What moves, moves as it does in play: only the clock of the engine counts here, however long a picture takes.
func film(film_name: String, secs: float, fps: int) -> void:
	var t := Time.get_ticks_msec()
	var at := out.path_join(film_name)
	DirAccess.make_dir_recursive_absolute(at)
	for i in roundi(secs * fps):
		await step(1.0 / fps)
		var img: Image = await Snap.take(get_tree(), 1)
		img.save_jpg(at.path_join("%04d.jpg" % i), 0.92)
	OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-framerate", str(fps), "-i", at.path_join("%04d.jpg"), "-c:v", "libx264", "-crf", "18", "-pix_fmt", "yuv420p", at + ".mp4"])
	print("film %s: %.1f s of play in %.0f s" % [film_name, secs, (Time.get_ticks_msec() - t) / 1000.0])


## The processor's share: scripts, bodies, people, without drawing.
func pace(where: String) -> void:
	var took := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	for i in 600:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		last = now
	took.sort()
	print("%-26s %.2f ms a picture in the middle, %.2f one in twenty, %.2f at worst" % [where, took[300], took[570], took[599]])


## Drawn as in play and as fast as this machine can, while the traveller does whatever was ordered last.
func speed(where: String, secs: float) -> void:
	var w := get_window()
	var view := w.get_viewport_rid()
	var most := Engine.max_fps
	_draw_for_real(true)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(view, true)
	for i in 30:
		await get_tree().process_frame
	var took := PackedFloat32Array()
	var chip := PackedFloat32Array()
	var began := Time.get_ticks_usec()
	var last := began
	while last - began < secs * 1.0e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		chip.append(Quality.gpu_time(w))
		last = now
	if not Quality.high_view(w):
		RenderingServer.viewport_set_measure_render_time(view, false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	Engine.max_fps = most
	_draw_for_real(false)
	took.sort()
	chip.sort()
	var says := "%6.1f" % chip[chip.size() / 2] if chip[-1] > 0.0 else "does not say"
	print("%-22s %6.1f ms a picture in the middle, %6.1f one in twenty, %6.1f at worst; the graphics chip %s; drawn with %d x %d for %d x %d" % [where, took[took.size() / 2],
		took[took.size() * 19 / 20], took[-1], says, roundi(w.size.x * w.scaling_3d_scale), roundi(w.size.y * w.scaling_3d_scale), w.size.x, w.size.y])


func fit() -> void:
	Prefs.fullscreen(get_tree().root)          # as large as people play it; the Mac takes a second to get there
	_draw_for_real(true)
	var until := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	OS.unset_environment("WBW_STAY")
	await main.quality.fit()
	OS.set_environment("WBW_STAY", "1")
	_draw_for_real(false)
	print("fitted on %s with %s, enlarged by %s: %.2f million pixels, for a picture every %.1f ms" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(),
		"MetalFX" if Quality.scaler() == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL else "FSR2", main.quality.pixels / 1.0e6, main.quality.goal()])


func _draw_for_real(on: bool) -> void:
	if on:
		RenderingServer.render_loop_enabled = true
		get_tree().root.disable_3d = false
	else:
		Snap.blind(get_tree())


## Triangles and draw calls of the view: x, y in the picture itself, z, w in the shadow maps. Which level of a mesh is drawn goes by
## the pixels it covers, so the threshold is set as if the picture were as wide as the game draws it on "medium".
func cost() -> Vector4:
	var w := get_window()
	var was := w.mesh_lod_threshold
	w.mesh_lod_threshold = w.size.x / 1833.0
	await Snap.take(get_tree(), 2)
	w.mesh_lod_threshold = was
	var scene := Quality.scene_view(w).get_viewport_rid()
	var of := func(kind: RenderingServer.ViewportRenderInfoType, what: RenderingServer.ViewportRenderInfo) -> float:
		return RenderingServer.viewport_get_render_info(scene, kind, what)
	return Vector4(of.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		of.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		of.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		of.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))


func _told(where: String, c: Vector4) -> String:
	return "%-26s %5.2f M triangles %5d draws   shadows %5.2f M %5d   together %5.2f M %5d" % [where, c.x / 1e6, c.y, c.z / 1e6, c.w, (c.x + c.z) / 1e6, c.y + c.w]


## Sets the traveller down beside a lamp, beacon or view point. way: 0 looks towards the middle of the world, 1 away from it.
func _beside(at: Vector3, way: int) -> void:
	var w := main.world
	var there := w.at(at.x + 1.0, at.z + 1.0) if absf(at.y - w.land.y_at(at.x, at.z)) < 3.0 else at + Vector3(0.6, 0.3, 0.6)
	there.y = maxf(there.y, at.y)          # on a jetty and not under it
	main.player.warp(there, atan2(at.x, at.z) + PI * way)


func _places() -> Dictionary:
	var w := main.world
	var from := {arrival = w.arrival().origin}
	for of: Dictionary in [w.lamps, w.beacons, w.vistas, w.peaks]:
		for id: String in of:
			from[id] = of[id].global_position
	return from


func tour(secs: float) -> void:
	var from := _places()
	for id: String in from:
		for way in 2:
			_beside(from[id], way)
			await step(1.0)
			var here: String = "%s_%s_%s" % [main.world.id, id, ["in", "out"][way]]
			await speed(here, secs)
			var img: Image = await Snap.take(get_tree(), 3)
			img.save_jpg(out.path_join(here + ".jpg"), 0.88)


func late(name_: String) -> void:
	main._here = -INF                             # what is got ready ahead, for the next world, is not meant
	main.kiln._turn += 1
	var before := _had
	if name_:
		await _look(name_)
	else:
		var from := _places()
		for id: String in from:
			for way in 2:
				_beside(from[id], way)
				await step(0.4)
				await _look("%s %s" % [id, ["inwards", "outwards"][way]])
	print("%s: %d programs late" % [name_ if name_ else "everywhere in " + main.world.id, _had - before])


func _look(where: String) -> void:
	await Snap.take(get_tree(), 3)
	var now := _programs()
	if now > _had:
		print("LATE %s: %d programs of the graphics chip" % [where, now - _had])
	_had = now


## Those the chip was asked for because something is drawn, not counting the faster ones that take over from them by themselves.
func _programs() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) + \
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW)


func survey() -> void:
	var from := _places()
	var found: Array[Array] = []
	for id: String in from:
		for way in 2:
			_beside(from[id], way)
			await step(0.2)
			found.append(["%s %s" % [id, ["inwards", "outwards"][way]], await cost()])
			print(_told(found[-1][0], found[-1][1]))
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[1].x + a[1].z > b[1].x + b[1].z)
	print("the dearest: ", ", ".join(found.slice(0, 5).map(func(f: Array) -> String: return "%s %.2f M" % [f[0], (f[1].x + f[1].z) / 1e6])))


## Where the feet go, for the test hands and for a person's keys alike.
func feet(to: Vector2) -> void:
	Keys.bot_move = to
	if Keys.bot:
		return
	for k: Array in [["right", to.x], ["left", -to.x], ["forward", to.y], ["back", -to.y]]:
		if k[1] > 0.0:
			Input.action_press(k[0], k[1])
		else:
			Input.action_release(k[0])
