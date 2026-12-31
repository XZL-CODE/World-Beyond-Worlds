extends Node
## What one can do in the houses of the lake besides looking: dye a cloth, tap the mended bowls, and see an oar where the ferrywoman lives.
## The mill looks after itself, see mill.gd.

const LINEN := Color(1, 1, 1)
const LEAF := Color(0.55, 0.66, 0.38)                                   ## as it comes out of the vat
const BLUES: Array[Color] = [Color(0.45, 0.68, 0.86), Color(0.20, 0.38, 0.66), Color(0.10, 0.18, 0.40)]     ## after one, two, three dips

var _world: World
var _cloth: Prop
var _busy := false
var _dips := 0
var _bowl := 0


func setup(world: World) -> void:
	_world = world
	name = "Homes"
	if world.rooms.has("bamboo_house_b"):
		_vat(world.rooms.bamboo_house_b)
	if world.rooms.has("bamboo_house_a_2"):
		_oar(world.rooms.bamboo_house_a_2)
	if world.rooms.has("mender_house"):
		var r: Room = world.rooms.mender_house
		r.does("play_n_glass_1", _tap.bind(r))
		(r.spots.play_n_glass_1 as Spot).label = "home.mender_house.tap"
		for s: Spot in r.spots.values() + [r.doors[0].spot]:          # Su sits near by, and she is not meant every time
			s.rank = 2


func _add(room: Room, prop: String, at: Transform3D) -> Prop:
	var p := Prop.make(prop, false)
	p.transform = at
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for m in p.meshes:
		m.set_instance_shader_parameter("i_still", 1.0)
	room.inner.add_child(p)
	return p


## ------------------------------------------------------------------ the dye house

func _vat(room: Room) -> void:
	_cloth = _add(room, "dye_cloth", room.inner.data.marks.dip)
	room.does("play_splash_1", _dip.bind(room))
	(room.spots.play_splash_1 as Spot).label = "home.bamboo_house_b.dip"


## Down into the vat and up again: green at first, and the air turns it blue. Every dip is a darker blue; after the third a new cloth hangs there.
func _dip(room: Room) -> void:
	if _busy:
		return
	_busy = true
	var top: Vector3 = (room.inner.data.marks.dip as Transform3D).origin
	var water := room.inner.at("dip").origin - Vector3.UP * 0.86
	var fresh := _dips == BLUES.size()
	room._face(_world.player, water)
	_world.player.figure.play("pick")
	var t := _cloth.create_tween()
	if fresh:
		_dips = 0
		t.tween_property(_cloth, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_callback(_cloth.set_tint.bind(LINEN))
		t.tween_property(_cloth, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(self, "_busy", false, 0.0)
		return
	var to := BLUES[_dips]
	_dips += 1
	t.tween_property(_cloth, "position:y", top.y - 0.80, 0.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_callback(func() -> void:
		Sound.play("splash", water, -8.0)
		Fx.burst("splash", water, {amount = 0.15, size = 0.3})).set_delay(0.35)
	t.tween_interval(0.7)
	t.tween_callback(_cloth.set_tint.bind(LEAF.lerp(to, 0.25 * (_dips - 1))))
	t.tween_property(_cloth, "position:y", top.y, 1.1).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_callback(Sound.play.bind("splash", water, -14.0)).set_delay(0.3)
	t.tween_method(func(k: float) -> void: _cloth.set_tint(LEAF.lerp(to, 0.25 * (_dips - 1) * (1.0 - k) + k)), 0.0, 1.0, 2.6)
	t.tween_property(self, "_busy", false, 0.0)


## ------------------------------------------------------------------ Weiniang's house

## Two houses alike; over the beams of hers lies the second oar.
func _oar(room: Room) -> void:
	var p := _add(room, "ferry_oar", Transform3D())
	var hold: Vector3 = p.data.marks.hold.origin
	var along: Vector3 = (p.data.marks.hold2.origin - hold).normalized()
	var turn := Basis(Quaternion(along, Vector3.RIGHT))
	var ties: Transform3D = room.inner.data.marks.ties
	p.transform = Transform3D(turn, ties.origin + Vector3(-2.35, 0, 0) - turn * hold)


## ------------------------------------------------------------------ Su's room

## One bowl after another, the largest first. The more gold in it, the more it glitters.
func _tap(room: Room) -> void:
	_bowl = _bowl % 5 + 1
	var at := room.inner.at("bowl_%d" % _bowl).origin
	room._face(_world.player, at)
	_world.player.figure.play("pulse")
	await get_tree().create_timer(0.3, false).timeout
	Sound.note("n_glass", [0, 2, 4, 5, 7][_bowl - 1], at)
	Fx.burst("sparks", at, {amount = 0.12, size = 0.4, radius = 0.05, color = Color(1.0, 0.82, 0.45)})
