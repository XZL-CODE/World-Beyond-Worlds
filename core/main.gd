class_name Main
extends Node3D
## The journey itself: title, opening worlds, travelling between them. Everything else happens inside a World.

signal shown                          ## the paper has gone and the picture begins to appear

static var it: Main

var world: World
var player: Player
var travelling := false
var quality: Quality

var _sheet: CanvasLayer               ## blank paper, for while there is no world to look at


func _ready() -> void:
	it = self
	quality = Quality.new()
	add_child(quality)
	_sheet = _blank()
	Ui.title_chosen.connect(_on_title)
	Ui.journey_chosen.connect(func(w: String) -> void: travel(w))
	Ui.lamp_chosen.connect(_on_lamp)
	if OS.has_environment("WBW_STAY"):
		return
	title()


## A living picture of the world the traveller is in, with the title over it.
func title() -> void:
	if Save.has_journey():
		Game.recall()
	_sheet.show()
	Ui.open("title")
	await open(Game.world, false)
	Sound.music("title")
	Ui.open("title")
	await uncover(2.6)


func _on_title(what: String) -> void:
	if travelling:
		await get_tree().create_timer(0.1).timeout
		_on_title(what)
		return
	if what == "new":
		await cover(0.6)
		Game.fresh()
		await open("isles")
	else:
		await cover(0.5)
		enter()
	uncover(4.5 if world.opens_itself(Game.count("lamp") == 0) else 2.4)


## Makes a world and, when play is true, puts the traveller in it. The sheet of paper lies over it meanwhile; take it away with uncover().
func open(id: String, play := true) -> void:
	travelling = true
	_sheet.visible = not OS.has_environment("WBW_STAY")
	if world:
		Sound.still()
		world.queue_free()
		world = null
		player = null
		await get_tree().process_frame
	Game.world = id
	var w := World.of(id)
	var job := WorkerThreadPool.add_task(w.prepare)
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	world = w
	add_child(w)
	await w.raise()
	travelling = false
	if play:
		enter()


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


## To another world by the nest map: arrive at its last lamp.
func travel(id: String) -> void:
	if travelling:
		return
	if not Game.mote.is_empty():
		Game.leave_mote()
	Game.store()
	await cover(0.8)
	Game.lamp = ""
	await open(id)
	await uncover(1.8)


## Into the world inside something: the picture sinks into it first.
func descend(id: String) -> void:
	if travelling:
		return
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
	await travel(id)


## Into the small world inside a keepsake. The picture must already have sunk into it, see Keepsake.
func enter_mote(k: Keepsake) -> void:
	if travelling:
		return
	var p := player.global_position
	Game.store()
	Game.enter_mote(k.id, k.prop, [p.x, p.y, p.z, player.rotation.y])
	await cover(0.3)
	await open("mote")
	await uncover(1.6)


## One mote deeper: into the keepsake that stands in this one.
func deeper(kind: String) -> void:
	if travelling:
		return
	Game.deeper(kind)
	await cover(0.3)
	await open("mote")
	await uncover(1.6)


## Out of the motes, all the way, to where the keepsake stands.
func leave_mote() -> void:
	if travelling or Game.mote.is_empty():
		return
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
	Ui.quiet(true)
	Game.note("warden", "rode")
	var home := id == Game.WORLDS[0]
	if home:
		Game.next_round()
	Game.heal(99)
	Game.lamp = ""
	Game.world = id
	Game.store()
	await cover(0.35)
	var reading := {on = not lines.is_empty()}
	_read(lines, reading)
	await open(id, false)
	while reading.on:
		await get_tree().process_frame
	enter()
	player.hold(true)
	Ui.quiet(true)
	uncover(3.4)
	if home:
		await world.homecoming()
		return
	await world.arrive()
	await player.cam.release(2.2)
	player.hold(false)
	Ui.quiet(false)
	Ui.place("story." + id)


func _read(lines: Array[String], reading: Dictionary) -> void:
	if reading.on:
		await Ui.poem(lines, 4.5)
		reading.on = false


## ------------------------------------------------------------------ paper

## The picture fades to blank paper.
func cover(seconds := 0.8) -> void:
	if world == null or _sheet.visible:
		return
	var t := create_tween()
	t.tween_property(world.post, "paper", 1.0, seconds)
	await t.finished
	_sheet.show()


## The picture develops on the paper. Waits first until the world is drawn smoothly.
func uncover(seconds := 1.8) -> void:
	if world == null:
		return
	world.post.paper = 1.0
	world.post.passing = 0.0
	await settled()
	if world == null:
		return
	_sheet.hide()
	shown.emit()
	var t := create_tween()
	t.tween_property(world.post, "paper", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	await t.finished


## Waits, if the paper still lies over the picture, until it is taken away.
static func seen() -> void:
	if it and it._sheet.visible:
		await it.shown


## The first pictures of a world take long, because the machine has never drawn these things before: let them pass unseen.
## Then finds out how large this machine can draw it.
func settled(longest := 12.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var calm := 0
	var began := Time.get_ticks_msec()
	var last := began
	while calm < 6 and Time.get_ticks_msec() - began < longest * 1000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		calm = calm + 1 if now - last < 60 else 0
		last = now
	await quality.fit()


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


func _on_lamp(lamp: String) -> void:
	if world and world.lamps.has(lamp) and player:
		await cover(0.5)
		var t: Transform3D = world.lamps[lamp].seat()
		player.warp(t.origin, t.basis.get_euler().y)
		await uncover(0.8)
