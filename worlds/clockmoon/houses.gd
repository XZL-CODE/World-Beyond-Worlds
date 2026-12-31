extends Node3D
## What moves behind the doors of World 4, and what answers when one touches it: the clocks of Geng, the hand bells in the bell-ringer's room, the bell
## on the fox's counter. The rooms: tools/bake/clockmoon_workshops.py. A small world that has one of these houses furnishes it, too.
##   Houses.furnish(rooms.clock_house)

const Self := preload("res://worlds/clockmoon/houses.gd")
const SMALL := 10                    ## how many wall clocks have a pendulum of their own at most
const SWING := 5.4                   ## seconds the great pendulum takes to and fro: it is seven metres long
const FAR := 0.055                   ## and how far it goes, radians

var room: Room
var parts: Dictionary = {}           ## mark -> the thing that hangs there
var going := 1.0                     ## how fast the clocks go: 0 while somebody holds the pendulum
var _t := 0.0
var _said := false


static func furnish(r: Room) -> void:
	var h := Self.new()
	h.room = r
	h.name = "Moving"
	r.inner.add_child(h)


func _ready() -> void:
	match String(room.house.data.resource_path.get_file().get_basename()):
		"clock_house":
			_hang("clock_house_pendulum", "swing")
			_hang("clock_house_wheel", "wheel_a")
			_hang("clock_house_wheel_b", "wheel_b")
			for i in SMALL:
				_hang("clock_house_bob", "tick_%d" % (i + 1))
			room.does("play_lever_1", _hold_it)
		"bell_tower":
			for i in 5:
				var b := _hang("bell_tower_bell", "bell_%d" % (i + 1))
				if b:
					b.scale = Vector3.ONE * (1.25 - 0.13 * i)
			room.does("play_n_bell_1", _scale)
		"fox_shop":
			room.does("play_n_bell_top_1", _call_the_fox)


func _hang(prop: String, mark: String) -> Prop:
	if not room.inner.has_mark(mark) or not PropData.exists(prop):
		return null
	var p := Prop.make(prop, false)
	for m in p.meshes:
		m.set_instance_shader_parameter("i_still", 1.0)
	var at := Node3D.new()
	at.transform = room.inner.data.marks[mark]
	add_child(at)
	at.add_child(p)
	parts[mark] = p
	return p


func _process(delta: float) -> void:
	if not parts.has("swing"):
		return
	var inside := Room.within == room
	if inside != _said:                  # also when somebody is carried off, and nothing in here is drawn any more
		_said = inside
		_tick()
	if not is_visible_in_tree():
		return
	_t += delta * going
	parts.swing.rotation.z = FAR * sin(_t * TAU / SWING)
	# the great wheel moves on a tooth at every turn of the pendulum and rests in between
	var beat := _t / SWING * 2.0
	var step := floorf(beat) + smoothstep(0.0, 0.16, fposmod(beat, 1.0))
	if parts.has("wheel_a"):
		parts.wheel_a.rotation.z = -step * TAU / 30.0
	if parts.has("wheel_b"):
		parts.wheel_b.rotation.z = step * TAU / 15.0
	for i in SMALL:
		var bob: Prop = parts.get("tick_%d" % (i + 1))
		if bob:                      # each at a pace of its own
			bob.rotation.z = 0.26 * sin(_t * TAU / (0.72 + 0.083 * ((i * 7) % SMALL)) + i)


func _exit_tree() -> void:
	Sound.loop("clockwork", 0.0, self)


func _tick() -> void:
	Sound.loop("clockwork", 0.85 if _said and going > 0.5 else 0.0, self)


## Whoever holds the pendulum stops every clock in the house, and starts them again by letting go.
func _hold_it() -> void:
	var who := room.world.player
	who.hold(true)
	room._face(who, room.to_global(Vector3.ZERO))
	who.figure.play("pick")
	await get_tree().create_timer(0.3, false).timeout
	Sound.play("lever", who.global_position, -8.0, 1.3)
	create_tween().tween_property(self, "going", 0.0, 0.35)
	await get_tree().create_timer(0.4, false).timeout
	_tick()
	Sound.dip(14.0, 3.0)
	await get_tree().create_timer(1.4, false).timeout
	await Ui.talk(null, ["home.clock_house.hold"] as Array[String])
	who.hold(false)
	Sound.play("lever", who.global_position, -10.0, 1.6)
	await create_tween().tween_property(self, "going", 1.0, 0.5).finished
	_tick()


## The five hand bells one after the other, from the low one to the high one.
func _scale() -> void:
	var who := room.world.player
	who.hold(true)
	who.figure.play("pulse")
	for i in 5:
		var b: Prop = parts.get("bell_%d" % (i + 1))
		if b:
			Sound.note("n_bell", 5 + i, b.global_position, -9.0)
			var t := b.create_tween()
			for k in 5:
				t.tween_property(b, "rotation:z", 0.5 * (1.0 - k / 5.0) * (1.0 if k % 2 == 0 else -1.0), 0.14).set_trans(Tween.TRANS_SINE)
			t.tween_property(b, "rotation:z", 0.0, 0.14)
		await get_tree().create_timer(0.42, false).timeout
	who.hold(false)


func _call_the_fox() -> void:
	var who := room.world.player
	who.hold(true)
	who.figure.play("pulse")
	Sound.play("n_bell_top", who.global_position, -10.0, 1.5)
	await get_tree().create_timer(1.1, false).timeout
	Sound.play("fox", room.to_global(Vector3(0, 0.5, -3.5)), -4.0)
	await get_tree().create_timer(0.8, false).timeout
	await Ui.talk(null, ["home.fox_shop.bell"] as Array[String])
	who.hold(false)
