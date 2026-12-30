extends Node3D
## The five bells of the bamboo temple. The wind plays a phrase on them, they swing and throw rings of light, and it wants to hear it
## back: three notes, then four, then five. A wrong bell only makes the wind sigh and play it once more; after two of them the bell that
## comes next shines by itself. Ringing them for no reason is fine too.

signal answered(phrase: int)         ## that many phrases have been given back
signal solved
signal shining                       ## from now on the next bell shows itself

const PHRASES: Array = [[2, 3, 1], [0, 2, 4, 3], [4, 2, 3, 1, 0]]       ## bells from left to right, as one comes in
const ALL_OF_IT: Array[int] = [0, 1, 2, 3, 4, 2, 3, 1, 0, 2, 4]
const BEAT := 0.82                    ## seconds from note to note
const NEAR := 11.0                    ## metres from the middle at which the wind takes notice
const PATIENCE := 11.0                ## seconds until it plays the phrase again
const EYE := Vector3(3.6, 3.0, -1.5)  ## from here, seen from the temple's middle, neither post nor stair hides a bell
const LOOK := Vector3(1.26, 2.7, 2.92)

var done := false
var part := 0                        ## the phrase that is asked for
var given := 0                        ## how much of it has come back
var playing := false                  ## the wind has its turn
var awake := false                    ## the silence below the temple is gone
var wrongs := 0                       ## in this phrase

var _at: Array[Vector3] = []
var _hang: Array[Node3D] = []
var _tolls: Array[MeshInstance3D] = []
var _axis: Array[Vector3] = []
var _spots: Array[Spot] = []
var _swing := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _keep := PackedFloat32Array()     ## the glow a bell keeps because it was right
var _glow := PackedFloat32Array()
var _since := PackedFloat32Array()
var _hard := PackedFloat32Array()
var _middle := Vector3.ZERO
var _temple: Prop
var _shown := -1                      ## the phrase that has been shown in a picture of its own
var _wait := 1.6
var _turn := 0                        ## counts what is played, so that an old phrase stops when a new one begins


func setup(temple: Prop, already: bool, given_before: int) -> void:
	done = already
	part = given_before
	_temple = temple
	_middle = temple.global_position + Vector3.UP
	for i in 5:
		var m := temple.at("bell_%d" % (i + 1))
		_at.append(m.origin)
		var h := Node3D.new()
		h.position = m.origin
		h.rotation.y = m.basis.get_euler().y
		h.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it swings in _process
		add_child(h)
		h.add_child(Prop.make("bronze_bell", false) if PropData.exists("bronze_bell") else Prop.stand_in("bronze_bell"))
		_hang.append(h)
		_axis.append(Vector3.RIGHT)
		var t := MeshInstance3D.new()
		t.mesh = QuadMesh.new()
		t.material_override = Quads.mat("celadon_story_toll", 3)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
		t.position = m.origin - Vector3.UP * 0.75
		add_child(t)
		_tolls.append(t)
		var s := Spot.new("celadon.use.ring", 1.9, _touch.bind(i))
		s.position = Vector3(m.origin.x, _middle.y, m.origin.z) + (_middle - m.origin) * Vector3(0.14, 0, 0.14)
		add_child(s)
		_spots.append(s)
		for a: PackedFloat32Array in [_swing, _speed, _keep, _glow, _hard]:
			a.append(0.0)
		_since.append(9.0)
	_draw()


## Where one stands to ring this one.
func stand(i: int) -> Vector3:
	return _spots[i].global_position


## The bell that is wanted now, -1 while the wind plays.
func wanted() -> int:
	return -1 if done or playing or not awake else PHRASES[part][given]


## The light of a pulse rings the bell it is let out beside.
func on_pulse(at: Vector3, _reach: float, _power: int) -> void:
	var best := -1
	var near := 3.2
	for i in 5:
		var d := Vector2(at.x - _at[i].x, at.z - _at[i].z).length()
		if d < near and absf(at.y - _middle.y) < 3.0:
			near = d
			best = i
	if best >= 0:
		_touch(best)


## The last bell tower music: all of them, by themselves.
func ring_all(times := 1) -> void:
	for n in times:
		for i in ALL_OF_IT:
			if not is_inside_tree():
				return
			strike(i, 1.0, 0.0)
			await _pause(0.21)


func strike(i: int, hard: float, db := 0.0) -> void:
	_speed[i] += 2.3 * hard * (1.0 if _swing[i] >= 0.0 else -1.0)
	_since[i] = 0.0
	_hard[i] = hard
	Sound.note("n_bell", i, _at[i], db)
	set_process(true)


func _touch(i: int) -> void:
	World.current.player.figure.play("pulse")
	strike(i, 1.0)
	if done or playing or not awake:
		return
	_wait = PATIENCE
	if PHRASES[part][given] != i:
		await _wrong()
		return
	given += 1
	_keep[i] = 1.0
	if given < PHRASES[part].size():
		return
	given = 0
	wrongs = 0
	part += 1
	answered.emit(part)
	playing = true
	await _pause(0.7)
	Sound.play("favour", _middle, -6.0)
	Fx.ring(_middle - Vector3.UP, 4.0 + 5.0 * part, Color(1.0, 0.80, 0.46), 1.5)
	for k in 5:
		_keep[k] = 0.0
	if part >= PHRASES.size():
		done = true
		solved.emit()
		return
	await _pause(1.3)
	playing = false
	_play()


func _wrong() -> void:
	given = 0
	playing = true
	wrongs += 1
	_shown = -1
	Ui.toast("celadon.toast.sigh")
	for k in 5:
		_keep[k] = 0.0
	await _pause(0.5)
	Sound.play("gale", _middle, -7.0, 0.8)
	Fx.burst("leaves", _middle + Vector3.UP * 1.5, {amount = 0.6, radius = 4.0, color = Color(0.36, 0.44, 0.22)})
	for k in 5:
		_speed[k] += randf_range(-0.5, 0.5)
	await _pause(1.0)
	playing = false
	await _play()
	if wrongs == 2:
		shining.emit()


## The wind plays the phrase.
func _play() -> void:
	if done or playing:
		return
	_turn += 1
	var mine := _turn
	playing = true
	given = 0
	for k in 5:
		_keep[k] = 0.0
	var p := World.current.player
	var film := _shown != part and not p.held and p.is_on_floor() and _near(p)
	if film:
		_shown = part
		p.hold(true)
		var eye := Transform3D(Basis(), _temple.global_transform * EYE).looking_at(_temple.global_transform * LOOK)
		await p.cam.shot(p.cam.global_transform, eye, 0.9, 66.0)
	for i: int in PHRASES[part]:
		if not is_inside_tree() or done or mine != _turn:
			break
		Fx.burst("leaves", _at[i] - Vector3.UP * 0.6, {amount = 0.15, color = Color(0.36, 0.44, 0.22)})
		strike(i, 0.8, -1.0)
		await _pause(BEAT)
	if film and is_instance_valid(p):
		p.cam.release(0.9)
		p.hold(false)
	if mine != _turn:
		return
	playing = false
	_wait = PATIENCE


func _near(p: Player) -> bool:
	return Vector2(p.global_position.x - _middle.x, p.global_position.z - _middle.z).length() < NEAR


func _process(delta: float) -> void:
	var busy := false
	var p := World.current.player if World.current else null
	var shines := wanted() if wrongs > 1 else -1
	if p != null and _near(p) and awake and not done and not playing and not p.held:
		_wait -= delta
		if _wait < 0.0:
			_play()
	for i in 5:
		_speed[i] += (-_swing[i] * 9.5 - _speed[i] * 0.55) * delta
		_swing[i] += _speed[i] * delta
		_since[i] += delta
		_glow[i] = lerpf(_glow[i], _keep[i] if i != shines else 1.6 + 0.6 * sin(Sky3D.clock * 4.0), 1.0 - exp(-delta * 4.0))
		busy = busy or absf(_swing[i]) + absf(_speed[i]) > 0.01 or _since[i] < 4.0 or _glow[i] > 0.01
	if busy:
		_draw()
	elif done:
		set_process(false)


func _draw() -> void:
	for i in 5:
		_hang[i].rotation.x = _swing[i] * 0.42
		_tolls[i].visible = _since[i] < 4.0 or _glow[i] > 0.01
		_tolls[i].set_instance_shader_parameter("i_toll", Vector4(_glow[i], _hard[i], _since[i], 3.0))


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
