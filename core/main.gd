class_name Main
extends Node3D
## The journey itself: title, opening worlds, travelling between them. Everything else happens inside a World.

signal shown                          ## the paper has gone and the picture begins to appear

static var it: Main
static var going := 0                 ## since when (in milliseconds) the game is being closed, 0 while it is not

var world: World
var player: Player
var travelling := false               ## from the first step of a journey until the traveller stands in the other world
var quality: Quality
var kiln: Kiln
var progress := 1.0                   ## how much of the world that is being made is there,
var _from := 0.0                      ## and where the counting began: further on if another one was given up for it
var still := 0.0                      ## how much of a painted picture of the world lies over the blank paper: the title need not wait for the living one

var _sheet: CanvasLayer               ## blank paper, for while there is no world to look at
var _frame: CanvasLayer               ## where the painted picture hangs
var _hanging: Tween
var _untouched := false               ## the world behind the title is as one finds it on a new journey
var _veil: Tween                      ## the picture developing on the paper
var _look := 0                        ## counts pictures, so that only the newest one takes the paper away
var _settling := false
var _calm := 0.0                      ## seconds nothing much has moved
var _here := 0.0                      ## seconds this world has been there
var _job := -1                        ## a world being read on a thread


func _ready() -> void:
	it = self
	quality = Quality.new()
	add_child(quality)
	_sheet = _blank()
	kiln = Kiln.new()
	add_child(kiln)
	Ui.title_chosen.connect(_on_title)
	Ui.journey_chosen.connect(func(w: String) -> void: travel(w))
	Ui.lamp_chosen.connect(_on_lamp)
	get_tree().auto_accept_quit = false
	if OS.has_environment("WBW_STAY"):
		return
	if DisplayServer.get_name() != "headless":
		add_child(Diary.new())
		Updates.greet()
	title()


## The window is closed: what has been done since the last lamp is kept.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player:
			Game.store()
		Ui.depart()
	elif what == NOTIFICATION_EXIT_TREE and _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)     # the game is closed: no thread may outlive what it works on


## Closes the game; nothing else may. Godot 4.8 never comes back from quit() while jobs of low priority are still queued, and the
## pipelines it compiles in the background are such jobs (so are ours). So no new ones are asked for from now on, and the queue may run
## empty first. Whoever asks a second time, or has waited for six seconds, is let go at once: everything has been saved.
static func leave(tree: SceneTree, code := 0) -> void:
	if going > 0:
		if Time.get_ticks_msec() - going > 400:
			Updates.leave(true)
			OS.kill(OS.get_process_id())
		return
	going = maxi(Time.get_ticks_msec(), 1)
	if is_instance_valid(it) and it._sheet:
		it._sheet.show()
	tree.root.disable_3d = true
	for turn in 2:                    # what is drawn while the first one waits may have asked for a last few
		var last := WorkerThreadPool.add_task(func() -> void: pass)
		while not WorkerThreadPool.is_task_completed(last):
			if Time.get_ticks_msec() - going > 6000:
				Updates.leave(true)
				OS.kill(OS.get_process_id())
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(last)
	while Updates.busy() or is_instance_valid(it) and it._job >= 0 and not WorkerThreadPool.is_task_completed(it._job):
		if Time.get_ticks_msec() - going > 6000:
			Updates.leave(true)
			OS.kill(OS.get_process_id())
		await tree.process_frame
	Updates.leave()
	tree.quit(code)


## A living picture of the world the traveller is in, with the title over it. A journey that has begun is ended first.
func title() -> void:
	while travelling:
		await get_tree().process_frame
	if Save.has_journey():
		Game.recall()
	_untouched = not Save.has_journey()
	_sheet.show()
	_hang(Game.world)
	Ui.open("title")
	if world == null:
		Sound.music("title")
	await open(Game.world, false)
	Sound.music("title")
	await uncover(2.6)


func _on_title(what: String) -> void:
	if what == "new":
		Ui.before_setting_out()          # to read while the world is made; uncover() waits until it is put away
	_take_down(0.8)
	if what == "new" and travelling and not (_untouched and Game.world == Game.WORLDS[0]):
		kiln.drop()                      # nobody will see the world that is being made now
	while travelling:
		await get_tree().process_frame
	if what == "new" and progress < 1.0 and (kiln.dropped or Game.world == Game.WORLDS[0]):
		_from = progress                 # the wait goes on; only for another world that was all but there it begins anew
	if what == "new":
		await cover(0.6)
		Game.fresh()
		if _untouched and world and world.id == Game.world:
			enter()
		else:
			await open(Game.world)
	else:
		await cover(0.5)
		enter()
		if _come_home():
			return
	uncover(4.5 if world.opens_itself(Game.count("lamp") == 0) else 2.4)


## Makes a world and, when play is true, puts the traveller in it. The sheet of paper lies over it meanwhile; take it away with uncover().
## Nothing of the world is drawn before the graphics chip has all its programs, see Kiln: the window would stand still.
func open(id: String, play := true) -> void:
	travelling = true
	progress = _from
	_look += 1
	_sheet.visible = not OS.has_environment("WBW_STAY")
	var bare := get_tree().root.disable_3d and not kiln.dropped
	get_tree().root.disable_3d = true
	if world:
		Sound.still()
		world.queue_free()
		world = null
		player = null
		await get_tree().process_frame
		Ui.hud.forget()
	Game.world = id
	Sky3D.clock = 0.0          # nothing is seen now, so nothing is seen to jump
	kiln.fire(id)
	var w := World.of(id)
	_job = WorkerThreadPool.add_task(w.prepare)
	while not WorkerThreadPool.is_task_completed(_job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	_here = 0.0
	await kiln.asked()
	if kiln.dropped:                    # nobody wants to see this one any more: it never comes to be, or its programs would be asked for after all
		w.free()
		await kiln.burnt()
		travelling = false
		return
	world = w
	add_child(w)
	await w.raise()
	await kiln.burnt()
	if play:
		enter()                         # only now, or somebody would walk about unseen
	if going == 0 and not kiln.dropped:
		get_tree().root.disable_3d = bare
	travelling = false


func _process(delta: float) -> void:
	if travelling:
		# until the kiln has begun, its share is still that of the world before
		var far := (0.95 * kiln.share if kiln._busy else 0.0) if world == null else 0.05 + 0.90 * kiln.share + (0.05 if world.is_raised else 0.0)
		progress = maxf(progress, lerpf(_from, 1.0, minf(far, 0.97)))         # what is left is to see how fast it is drawn, see uncover()
		_calm = 0.0
		kiln.rest = false
		return
	if world == null or kiln.cold():
		return
	# the small worlds and the one that comes after this one are got ready while somebody reads, talks, stands about or looks at the title
	var still_here := player == null or player.velocity.length() < 0.2
	_calm = _calm + delta if still_here or Ui.page or Ui.speech.busy() else 0.0
	kiln.rest = _calm > 2.0
	_here += delta
	if _here > 20.0 and Game.WORLDS.has(world.id):
		kiln.ahead(["mote", Game.WORLDS[(Game.WORLDS.find(world.id) + 1) % Game.WORLDS.size()]])


## The traveller wakes at the last lamp, or arrives.
func enter() -> void:
	player = Player.new()
	player.world = world
	world.player = player
	world.add_child(player)
	var first := Game.count("lamp") == 0
	var t := world.arrival()
	if world.lamps.has(Game.lamp):
		t = world.lamps[Game.lamp].seat()
	player.warp(t.origin, t.basis.get_euler().y)
	Keys.hold_pointer(self, false)
	Ui.quiet(false)
	Sound.music(world.id)
	if not world.opens_itself(first):
		Ui.place("story." + world.id)
	world.begin(first)
	world._find_note()


## To another world by the nest map: to the lamp rested at last there, or to where one arrives.
func travel(id: String) -> void:
	if travelling:
		return
	travelling = true
	Game.store()
	await cover(0.8)
	if not Game.mote.is_empty():
		Game.leave_mote()
	Game.go(id)
	await open(id)
	if not _come_home():
		await uncover(1.8)


## Into the world inside something: the picture sinks into it first.
func descend(id: String) -> void:
	if travelling:
		return
	travelling = true
	player.hold(true)
	Ui.quiet(true)
	Sound.play("keepsake_in")
	if world.little:
		var mid := world.little.global_position
		var eye := player.cam.global_transform
		var close := mid + (eye.origin - mid).normalized() * world.little.radius * 0.7 + Vector3.UP * world.little.radius * 0.3
		player.cam.shot(eye, Transform3D(Basis(), close).looking_at(mid), 1.8, 46.0)
		create_tween().tween_property(world.post, "passing", 1.0, 1.8).set_ease(Tween.EASE_IN)
		await get_tree().create_timer(1.2, false).timeout
	travelling = false
	await travel(id)


## Into the small world inside a keepsake. The picture must already have sunk into it, see Keepsake.
func enter_mote(k: Keepsake) -> void:
	if travelling:
		return
	travelling = true
	var p := player.global_position
	var at := [p.x, p.y, p.z, player.rotation.y]
	Game.store()
	await cover(0.3)
	Game.enter_mote(k.id, k.prop, at)
	await open("mote")
	await uncover(1.6)


## One mote deeper: into the keepsake that stands in this one.
func deeper(kind: String) -> void:
	if travelling:
		return
	travelling = true
	Game.store()
	await cover(0.3)
	Game.deeper(kind)
	await open("mote")
	await uncover(1.6)


## Out of the motes, all the way, to where the keepsake stands.
func leave_mote() -> void:
	if travelling or Game.mote.is_empty():
		return
	travelling = true
	Game.store()
	player.hold(true)
	Ui.quiet(true)
	Sound.play("keepsake_out")
	await cover(0.7)
	var at := Game.leave_mote()
	await open(Game.world)
	player.warp(Vector3(at[0], at[1], at[2]), at[3])
	Game.store()
	await uncover(1.6)


## Out of this world and into the one that holds it. The picture must already be on its way to white. lines: a poem to read on the paper.
## From the last world it leads into the first, on its first morning.
func ascend(id: String, lines: Array[String] = []) -> void:
	if travelling:
		return
	travelling = true
	Ui.quiet(true)
	await cover(0.35)
	Game.note("warden", "rode")
	Game.go(id)
	Game.lamp = ""
	if id == Game.WORLDS[0]:
		Game.next_round()
	Game.heal(99)
	Game.store()
	var reading := {on = not lines.is_empty()}
	_read(lines, reading)
	await open(id, false)
	travelling = true
	while reading.on:
		await get_tree().process_frame
	enter()
	travelling = false
	if _come_home():
		return
	player.hold(true)
	Ui.quiet(true)
	uncover(3.4)
	await world.arrive()
	await player.cam.release(2.2)
	player.hold(false)
	Ui.quiet(false)
	Ui.place("story." + id)


## The first morning of a new round. It is owed until it has been seen to its end, whatever comes between.
func _come_home() -> bool:
	if not Game.homing or world.id != Game.WORLDS[0]:
		return false
	player.hold(true)
	Ui.quiet(true)
	uncover(3.4)
	world.homecoming()
	return true


func _read(lines: Array[String], reading: Dictionary) -> void:
	if reading.on:
		await Ui.poem(lines, 4.5)
		reading.on = false


## ------------------------------------------------------------------ paper

## The picture fades to blank paper.
func cover(seconds := 0.8) -> void:
	if world == null or _sheet.visible:
		return
	if _veil:
		_veil.kill()
	var t := create_tween()
	t.tween_property(world.post, "paper", 1.0, seconds)
	await t.finished
	_sheet.show()


## The picture develops on the paper. Waits first until the world is drawn smoothly.
func uncover(seconds := 1.8) -> void:
	if world == null:
		return
	_look += 1
	var mine := _look
	world.post.paper = 1.0
	world.post.passing = 0.0
	await settled()
	if mine != _look:
		return
	progress = 1.0
	_from = 0.0
	if Ui.setting_out:                     # somebody still reads: all is ready, and the first picture is not missed
		get_tree().paused = true
		while Ui.setting_out:
			await Ui.closed
		if mine != _look:
			return
	_sheet.hide()
	shown.emit()
	if still > 0.0 and player == null:
		world.post.paper = 0.0             # the living picture takes the place of the painted one
		await _take_down(seconds)
		return
	_veil = create_tween()
	_veil.tween_property(world.post, "paper", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	await _veil.finished


## Waits, if the paper still lies over the picture, until it is taken away.
static func seen() -> void:
	if it and it._sheet.visible:
		await it.shown


## The first pictures of a world take long, because the machine has never drawn these things before: let them pass unseen.
## Then finds out how large this machine can draw it. Nobody may walk about meanwhile, unseen as well. When another picture is begun
## before this one is there, that one goes on from here, and lets go of the hands at its end.
func settled(longest := 12.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mine := _look
	_settling = true
	Keys.numb = true
	# whoever looks at another window meanwhile, or at the settings, finds the paper still there: nothing is drawn now, so nothing can get ready
	while mine == _look and not quality.drawn():
		await get_tree().process_frame
	var calm := 0
	var began := Time.get_ticks_msec()
	var last := began
	while mine == _look and calm < 6 and Time.get_ticks_msec() - began < longest * 1000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		# there is no world for a while when another one is chosen meanwhile
		calm = calm + 1 if now - last < 60 and world and (world.little == null or world.little.made) else 0
		last = now
	if mine == _look:
		await quality.fit()
	while mine == _look and quality._fitting:      # begun anew meanwhile
		await get_tree().process_frame
	if mine == _look:
		_settling = false
		Keys.numb = false


func _blank() -> CanvasLayer:
	var l := CanvasLayer.new()
	l.name = "Sheet"
	l.layer = 0
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/post.gdshader")
	m.set_shader_parameter("u_noise", load("res://art/noise.png"))
	m.set_shader_parameter("u_paper", 1.0)
	r.material = m
	l.add_child(r)
	add_child(l)
	return l


## A painted picture of the world on the paper, as the title will see it (tools/bake/title.gd paints them).
func _hang(id: String) -> void:
	var path := "res://art/title/%s.webp" % id
	if OS.has_environment("WBW_STAY") or not ResourceLoader.exists(path):
		return
	if _frame == null:
		_frame = CanvasLayer.new()
		_frame.layer = 0
		var r := TextureRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_frame.add_child(r)
		add_child(_frame)
	(_frame.get_child(0) as TextureRect).texture = load(path)
	_frame.show()
	_fade_still(1.0, 0.9)


func _take_down(seconds: float) -> void:
	if still <= 0.0:
		return
	await _fade_still(0.0, seconds).finished
	if still <= 0.0:
		_frame.hide()


func _fade_still(to: float, seconds: float) -> Tween:
	if _hanging:
		_hanging.kill()
	_hanging = create_tween()
	_hanging.tween_method(func(k: float) -> void:
		still = k
		(_frame.get_child(0) as TextureRect).modulate.a = k, still, to, seconds).set_trans(Tween.TRANS_SINE)
	return _hanging


func _on_lamp(lamp: String) -> void:
	# a boat lets go of whoever is taken elsewhere; what follows a path of its own does not
	if player and (player.held or player.mode == Player.Mode.RIDE and not (player.seat and player.seat.get_parent() is Boat)):
		Ui.toast("ui.toast.riding")
	elif not travelling and player and world.lamps.has(lamp):
		await cover(0.5)
		if travelling:
			return
		var t: Transform3D = world.lamps[lamp].seat()
		player.warp(t.origin, t.basis.get_euler().y)
		await uncover(0.8)
