extends Node3D
## Five chimes frozen in the lake. Melted free, a chime sounds; they stay free from the lowest note to the highest, and one that comes
## too early is taken back by the cold; from then on the one whose turn it is shines a little. They hum in their ice when somebody is near, the lower the larger; and whoever pulls the rope
## in the bell tower hears all five in turn, and sees each answer with a pillar of light.

signal rang(right: bool)
signal solved

const Thaw := preload("res://worlds/clockmoon/thaw.gd")
const TURN: Array[int] = [2, 0, 3, 1, 4]     ## the place of chime 1..5 in the tune
const DEGREE: Array[int] = [0, 2, 3, 4, 7]   ## what they play, on the world's scale
const HUM := 17.0                    ## metres at which one hears them through the ice
const GLOW := Color(1.0, 0.80, 0.48)

var ice: Array[Thaw] = []
var free := 0                        ## how many are free, from the lowest
var done := false
var playing := false                 ## the tower is asking them now
var early := 0                       ## how often one has come too soon in this visit

var _props: Array[Prop] = []
var _light: Array[MeshInstance3D] = []
var _strikes: Array[Vector3] = []
var _hum := 0.0


## places: chime_1..5 of the land. already: how many were free before this visit.
func setup(places: Array[Vector3], middle: Vector3, already: int) -> void:
	free = already
	done = free >= 5
	for i in 5:
		var size := 1.5 - 0.13 * TURN[i]
		var p := Prop.make("chime") if PropData.exists("chime") else Prop.stand_in("chime")
		p.position = places[i]
		p.rotation.y = World.toward(places[i], middle)
		p.scale = Vector3.ONE * size
		add_child(p)
		_props.append(p)
		_strikes.append(places[i] + Vector3.UP * size)
		var t := Thaw.new()
		t.position = places[i]
		t.rotation.y = p.rotation.y
		add_child(t)
		t.freeze_in("chime_ice", size, TURN[i] < free)
		t.melted.connect(_sound.bind(i))
		ice.append(t)
		var l := Fx.column(GLOW, 0.9 * size, 46.0, 0.25)
		l.position = places[i]
		add_child(l)
		Fx.fade(l, 0.16 if TURN[i] < free else 0.0, 0.0)
		_light.append(l)


## The chime whose turn it is.
func next() -> int:
	return TURN.find(mini(free, 4))


## The lowest one that is still in its ice and near enough to be heard, or -1.
func heard(p: Vector3) -> int:
	for i in 5:
		if not ice[i].gone and p.distance_to(_props[i].position) < HUM:
			return i
	return -1


func _sound(i: int) -> void:
	await get_tree().create_timer(0.45, false).timeout
	if not is_inside_tree():
		return
	_ring(i, 2.0)
	if TURN[i] == free:
		free += 1
		Fx.fade(_light[i], 0.16, 2.0)
		rang.emit(true)
		if early > 0 and free < 5:
			Fx.fade(_light[next()], 0.45, 3.0)
		if free >= 5:
			done = true
			await get_tree().create_timer(1.8, false).timeout
			if is_inside_tree():
				solved.emit()
		return
	early += 1
	rang.emit(false)
	Fx.fade(_light[next()], 0.45, 2.0)       # from now on the one whose turn it is shines faintly
	await get_tree().create_timer(1.6, false).timeout
	if is_inside_tree():
		ice[i].freeze()


func _ring(i: int, db := 0.0) -> void:
	var at := _strikes[i]
	Sound.note("n_chime", DEGREE[TURN[i]], at, db)
	Sound.note("n_bell", DEGREE[TURN[i]], at, db - 7.0)
	Fx.ring(_props[i].position + Vector3.UP * 0.1, 7.0, GLOW, 1.2)
	Fx.burst("light", at, {amount = 0.6})
	var p := _props[i]
	var t := create_tween()
	for k in 5:
		t.tween_property(p, "rotation:z", 0.035 * (1.0 - k / 5.0) * (1.0 if k % 2 == 0 else -1.0), 0.13)
	t.tween_property(p, "rotation:z", 0.0, 0.1)


## All five from the lowest to the highest, each with its light.
func play_all(each := 0.9) -> void:
	if playing:
		return
	playing = true
	for k in 5:
		var i := TURN.find(k)
		_ring(i, 3.0)
		Fx.fade(_light[i], 1.0, 0.15)
		_dim(i, each * 1.8)
		await get_tree().create_timer(each, false).timeout
		if not is_inside_tree():
			return
	playing = false


func _dim(i: int, after: float) -> void:
	await get_tree().create_timer(after, false).timeout
	if is_inside_tree():
		Fx.fade(_light[i], 0.16 if TURN[i] < free else (0.45 if early > 0 and i == next() else 0.0), 1.6)


## Under the ice they hum, one after the other, for whoever stands by.
func _process(delta: float) -> void:
	if done or playing:
		return
	_hum -= delta
	if _hum > 0.0:
		return
	_hum = 2.4
	var w := World.current
	if w == null or w.player == null:
		return
	var i := heard(w.player.global_position)
	if i >= 0:
		Sound.note("n_glass", DEGREE[TURN[i]], _strikes[i], -9.0)
		Fx.ring(_props[i].position + Vector3.UP * 0.08, 2.6, Color(0.62, 0.80, 1.0), 1.5)
