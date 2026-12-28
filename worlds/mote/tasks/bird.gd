extends "res://worlds/mote/tasks/task.gd"
## A songbird goes from perch to perch and waits to be followed.

const PERCH := 0.98                   ## how high it sits
const SHY := 3.6                      ## metres at which it flies on

var bird: MeshInstance3D

var _at: Array[Vector3] = []
var _here := 0
var _flight := -1.0
var _secs := 1.6
var _mat := ShaderMaterial.new()
var _sing := 1.5
var _gleam: MeshInstance3D


func lay() -> void:
	_at = world.trail(clampi(4 + world.depth, 5, 8))
	_at.append(world.place("landmark") + (world.place("arrival") - world.place("landmark")).normalized() * 5.0)
	_at[-1].y = world.land.y_at(_at[-1].x, _at[-1].z)
	for i in _at.size():
		world.put("fence_post", _at[i], i * 1.3, 1.0, false)
		_at[i].y += PERCH
	_mat.shader = load("res://shaders/mote_bird.gdshader")
	bird = MeshInstance3D.new()
	bird.mesh = PropData.of("songbird").levels[0]
	bird.material_override = _mat
	bird.scale = Vector3.ONE * 2.3
	bird.position = _at[0]
	bird.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(bird)
	_gleam = Fx.gleam(Color(WARM, 0.35), 0.9, 0.3)
	add_child(_gleam)


func goal() -> Dictionary:
	return {text = "mote.goal.bird", at = func() -> Vector3: return _at[_here], have = func() -> int: return _here, most = _at.size() - 1}


func _process(delta: float) -> void:
	if world.player == null:
		return
	_gleam.global_position = bird.global_position + Vector3.UP * 0.15
	_sing -= delta
	if _sing < 0.0:
		_sing = randf_range(2.6, 5.0)
		Sound.play("songbird", bird.global_position)
	if _flight >= 0.0:
		_fly(delta)
		return
	var p := world.player.global_position
	# it looks about, and mostly at whoever comes
	var look := p - bird.global_position
	var yaw := atan2(-look.x, -look.z) + 0.7 * sin(floorf(Sky3D.clock * 1.3) * 2.4)
	bird.rotation = Vector3(0, lerp_angle(bird.rotation.y, yaw, 1.0 - exp(-delta * 14.0)), 0)
	if reached(_at[_here] - Vector3.UP * PERCH, SHY, 4.0) and not over:
		if _here == _at.size() - 1:
			finish()
			return
		_flight = 0.0
		_secs = 0.9 + _at[_here].distance_to(_at[_here + 1]) / 17.0
		Sound.play("songbird", bird.global_position)
		Fx.burst("feathers", bird.global_position, {amount = 0.4})
		Game.note("perch", str(_here))


func _fly(delta: float) -> void:
	_flight += delta / _secs
	var a := _at[_here]
	var b := _at[_here + 1]
	var high := 3.0 + a.distance_to(b) * 0.12
	var on := func(t: float) -> Vector3:
		var p := a.lerp(b, t)
		p.y += high * sin(PI * t) + sin(t * TAU * 2.0) * 0.4 * (1.0 - t)
		return Vector3(p.x, maxf(p.y, world.land.y_at(p.x, p.z) + 1.0 * sin(PI * t)), p.z)
	var t := smoothstep(0.0, 1.0, _flight)
	var here: Vector3 = on.call(t)
	var ahead: Vector3 = on.call(minf(t + 0.02, 1.0)) - here
	bird.global_position = here
	if ahead.length() > 0.01:
		bird.rotation = Basis.looking_at(ahead).get_euler()
	_mat.set_shader_parameter("u_fly", smoothstep(0.0, 0.08, _flight) * smoothstep(1.0, 0.94, _flight))
	if _flight >= 1.0:
		_flight = -1.0
		_here += 1
		bird.global_position = b
