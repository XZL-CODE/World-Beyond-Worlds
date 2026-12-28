class_name Main
extends Node3D
## The journey itself: title, opening worlds, travelling between them. Everything else happens inside a World.

static var it: Main

var world: World
var player: Player
var travelling := false


func _ready() -> void:
	it = self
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
	await open(Game.world, false)
	Ui.open("title")


func _on_title(what: String) -> void:
	if what == "new":
		Game.fresh()
		await open("isles")
	else:
		enter()


## Makes a world and, when play is true, puts the traveller in it.
func open(id: String, play := true) -> void:
	travelling = true
	if world:
		world.queue_free()
		world = null
		player = null
		await get_tree().process_frame
	Game.world = id
	var path := "res://worlds/%s/world.gd" % id
	var w: World = (load(path) if ResourceLoader.exists(path) else World).new()
	w.id = id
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
	Ui.place("story." + world.id)
	world.begin(first)


## To another world by the nest map: arrive at its last lamp.
func travel(id: String) -> void:
	if travelling:
		return
	Game.store()
	await _paper(1.0, 0.8)
	Game.lamp = ""
	await open(id)
	world.post.paper = 1.0
	await _paper(0.0, 1.6)


## Out of this world and into the one that holds it.
func ascend(id: String) -> void:
	Game.note("warden", "rode")
	await travel(id)


func _paper(to: float, seconds: float) -> void:
	var t := create_tween()
	t.tween_property(world.post, "paper", to, seconds)
	await t.finished


func _on_lamp(lamp: String) -> void:
	if world and world.lamps.has(lamp) and player:
		await _paper(1.0, 0.5)
		var t: Transform3D = world.lamps[lamp].seat()
		player.warp(t.origin, t.basis.get_euler().y)
		await _paper(0.0, 0.8)
