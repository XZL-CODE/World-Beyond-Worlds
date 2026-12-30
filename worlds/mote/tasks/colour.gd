extends "res://worlds/mote/tasks/task.gd"
## The colour has gone out of this land, but for a few places that still have it. Each one found gives its colour back.

const SIZE := 80                      ## of the map that says where colour is missing
const HAS := 4.5                      ## metres round it that never lost it
const GIVES := 34.0
const COLOURS: Array[Color] = [Color(1.0, 0.80, 0.28), Color(0.36, 0.55, 1.0), Color(0.42, 0.85, 0.50), Color(0.72, 0.50, 1.0), Color(1.0, 0.62, 0.40)]

var _at: Array[Vector3] = []
var _lights: Array[Node3D] = []
var _wide := PackedFloat32Array()     ## how far the colour of each reaches now
var _to := PackedFloat32Array()
var _bytes := PackedByteArray()
var _image: Image
var _map: ImageTexture
var _wait := 0.0


func lay() -> void:
	_at = world.apart(clampi(3 + world.depth / 2, 3, 5), 20.0)
	for i in _at.size():
		_lights.append(glow(_at[i] + Vector3.UP * 0.9, COLOURS[i], 1.0, 3.0))
		_wide.append(HAS)
		_to.append(HAS)
	_bytes.resize(SIZE * SIZE)
	_image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, _bytes)
	_map = ImageTexture.create_from_image(_image)
	_draw()
	RenderingServer.global_shader_parameter_set("g_hush", _map)


func goal() -> Dictionary:
	return {text = "mote.goal.colour", at = _next, have = _have, most = _at.size()}


func _have() -> int:
	return _lights.filter(func(l: Node3D) -> bool: return not l.visible).size()


func _next() -> Vector3:
	var left := {}
	for i in _at.size():
		if _lights[i].visible:
			left[i] = _at[i]
	return next_of(left) if left else _at[0]


func _process(delta: float) -> void:
	if world.player == null:
		return
	if not over:
		for i in _at.size():
			if _lights[i].visible and reached(_at[i], 2.4):
				_find(i)
	var moving := false
	for i in _wide.size():
		if _to[i] - _wide[i] > 0.2:
			_wide[i] = lerpf(_wide[i], _to[i], 1.0 - exp(-delta * 1.1))
			moving = true
	_wait -= delta
	if moving and _wait <= 0.0:
		_wait = 0.07
		_draw()


func _find(i: int) -> void:
	_lights[i].visible = false
	_to[i] = GIVES
	Sound.note("n_bell", _have() * 2, _at[i])
	Sound.play("hush_clear", _at[i], -4.0)
	Fx.burst("petals", _at[i] + Vector3.UP, {color = COLOURS[i], size = 1.3})
	Fx.ring(_at[i], 7.0, Color(COLOURS[i], 0.8), 1.4)
	if _have() == _at.size():
		for k in _to.size():
			_to[k] = 260.0
		finish()
	else:
		Ui.toast("mote.toast.colour.%d" % (i + 1))


func _draw() -> void:
	var step := world.land.span / SIZE
	var half := world.land.span * 0.5
	for j in SIZE:
		var z := (j + 0.5) * step - half
		var near := range(_at.size()).filter(func(k: int) -> bool: return absf(z - _at[k].z) < _wide[k] + 7.3)      # the others leave this row as it is
		for i in SIZE:
			var x := (i + 0.5) * step - half
			var out := 1.0
			for k: int in near:
				var d := Vector2(x - _at[k].x, z - _at[k].z).length() - _wide[k]
				out = minf(out, clampf(0.485 + d / 14.0, 0.0, 1.0))
			_bytes[j * SIZE + i] = int(out * 255.0)
	_image.set_data(SIZE, SIZE, false, Image.FORMAT_L8, _bytes)
	_map.update(_image)
