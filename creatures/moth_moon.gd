class_name MoonMoth
extends Warden
## The moon moth, warden of the fourth world: wings 20 m across, pale as moonlight. It sleeps in a cocoon in the red plum tree.
##   var m := MoonMoth.new();  m.world = self;  add_child(m)
##   m.hang(place("moth_tree"), yaw)            the cocoon hangs there from now on, if one wants to see it before its hour
##   await m.come(place("moth_tree"), yaw)      it hatches (15 s), floats down in front of the tree and lies there, looking along yaw
##   await m.wait_for_rider()                   until the traveller sits behind its head
##   await m.carry(Warden.path([...]), 60.0)    off along a curve that begins anywhere
##   await m.go()                               up and away, out of sight
##   m.wake(1.0, 8.0)                           light stirs in the cocoon before its hour;   m.lie_ready()  it has hatched already
## It bends in shaders/moth_moon.gdshaderinc. It is drawn to light: lamps, beacons, the traveller's lantern.

signal hatched                       ## it has let go of the tree

const HATCH := 15.0                  ## seconds from the first tremble to the last snowflake
const STAND := 1.15                  ## its middle above the ground when it lies there
const HOOK := Vector3(0.4, 7.7, -4.0)    ## the bough of clockmoon_great_plum it hangs from, seen from the foot of the tree
const FORE := Vector2(0.70, 0.34)    ## where the wings turn, x and y; as in the shader
const HIND := Vector2(0.62, 0.20)
const PLUM := Color(0.50, 0.055, 0.11)

var data: PropData
var cocoon: Prop                     ## give it one that hangs already, or let hang() make it
var lying := false                   ## at rest in the snow
var glow := 0.0                      ## how much light is in the silk
var light: OmniLight3D

var _rig: Node3D                     ## the body: it bobs and nods round the seat
var _coat: ShaderMaterial
var _silk: ShaderMaterial
var _shell: ShaderMaterial
var _seat_at: Vector3
var _hook := Vector3.INF
var _berth := Transform3D.IDENTITY
var _yaw := 0.0
var _hatching := false
var _stir := 0.0                     ## how far the light in the cocoon has woken before it opens
var _size := 1.0
var _open := Vector4.ONE             ## fore, hind, tails, resting; as in the shader
var _rest := Vector4.ZERO            ## how far down each wing may sink here: fore right, fore left, hind right, hind left
var _beat := 0.0                     ## phase of the wings
var _amp := 0.0
var _middle := 0.3                   ## round which they beat
var _raise := 0.0                    ## how far they are opened upward while it rests
var _glide := 0.0                    ## 1 while it holds its wings still and lets the air carry it
var _glide_in := 6.0
var _breath := 0.0
var _legs := 1.0
var _trail := 0.0
var _swing := 0.0
var _wave := 0.0
var _curl := 0.0
var _slack := 0.0                    ## bank, a little later
var _head := Vector2.ZERO            ## turned left, raised
var _gaze := Vector3.INF             ## what it looks at
var _look_in := 0.0
var _feel := 0.0                     ## phase of the antennae
var _spread := 0.0
var _flick := 0.0
var _weight := 0.0                   ## sinks a little under whoever climbs on
var _heading := 0.0
var _from := Basis.IDENTITY          ## where carry() began, to turn out of slowly
var _turned := 1.0
var _moved := false                  ## follow() has moved it this frame
var _time := 0.0
var _loose := 0.0                    ## how much it strays from its path
var _waver := Vector3.ZERO           ## and where to
var _end := Vector3.INF              ## where it means to stop, or INF
var _told := 5.0
var _seated := false
var _wings: StaticBody3D
var _wing_shape: CollisionShape3D
var _body_shape: CollisionShape3D
var _dust: GPUParticles3D
var _snow: GPUParticles3D


func _init() -> void:
	super()
	name = "MoonMoth"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	data = PropData.of("moth_moon")
	_coat = _material("moth_moon")
	_silk = _material("moth_moon_wing")
	_silk.set_shader_parameter("u_paint", load("res://art/moth_moon.png"))
	_seat_at = data.marks.seat.origin
	_rig = Node3D.new()
	_rig.name = "Body"
	add_child(_rig)
	var m := MeshInstance3D.new()
	m.mesh = data.levels[0]
	for i in data.kinds[0].size():
		m.set_surface_override_material(i, _silk if data.kinds[0][i] == "moth_moon_wing" else _coat)
	m.custom_aabb = AABB(Vector3(-13, -11, -9), Vector3(26, 24, 28))
	_rig.add_child(m)
	light = OmniLight3D.new()
	light.light_color = Color(0.74, 0.86, 1.0)
	light.omni_range = 17.0
	light.omni_attenuation = 1.3
	light.light_specular = 0.15
	light.shadow_enabled = false
	light.position = Vector3(0, 3.6, 0.8)
	_rig.add_child(light)
	_make_shore()
	_make_dust()


func _ready() -> void:
	_follow_back()


## ------------------------------------------------------------------ what the story asks for

## The cocoon hangs in the tree that stands here; it will open towards yaw.
func hang(at: Vector3, yaw := 0.0) -> void:
	_yaw = yaw
	var tree := Transform3D(Basis(Vector3.UP, yaw - 0.38), at)
	for t in world.land.transforms("plum"):
		if Vector2(t.origin.x - at.x, t.origin.z - at.z).length() < 4.0:
			tree = t
	_hook = tree * HOOK
	_shell = _material("moth_moon_cocoon")
	if cocoon == null:
		Mats.set_kind("moth_moon_cocoon", _shell)
		cocoon = Prop.make("cocoon" if PropData.exists("cocoon") else "moth_moon_cocoon", false)
		cocoon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cocoon.position = _hook
		cocoon.rotation.y = yaw
		world.add_child(cocoon)
	_hook = cocoon.global_position
	for m in cocoon.meshes:
		m.material_override = _shell
	_rig.visible = false
	light.visible = false
	global_position = _hook + Vector3.DOWN * 1.7


## Light wakes in the cocoon and breathes there until it opens.
func wake(to := 1.0, seconds := 6.0) -> void:
	create_tween().tween_property(self, "_stir", to, seconds)


## It has hatched before this visit: it lies in the snow in front of the tree, and the cocoon hangs open.
func lie_ready() -> void:
	_berth = _find_berth(Vector3(_hook.x, 0, _hook.z), _yaw)
	_shell.set_shader_parameter("u_light", 0.0)
	_shell.set_shader_parameter("u_slit", 1.0)
	_middle = 0.1
	_heading = _yaw
	_rig.visible = true
	light.visible = true
	_settle()


## The cocoon trembles, glows and opens. The moth climbs out, small and crumpled, hangs there while its wings grow, lets go, floats
## down like a leaf and lies in the snow in front of the tree.
func come(at: Vector3, yaw := 0.0) -> void:
	if _shell == null:
		hang(at, yaw)
	_hatching = true
	lying = false
	_berth = _find_berth(at, _yaw)
	_open = Vector4(0.0, 0.0, 0.0, 0.0)
	_middle = 1.0
	_legs = 1.0
	var out := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var side := Vector3(-out.z, 0, out.x)
	var t := 0.0
	var told := 0
	while t < HATCH and is_inside_tree():
		await get_tree().process_frame
		var delta := get_process_delta_time()
		t = minf(HATCH, t + delta)
		told = _tell(t, told)
		# the cocoon: small shudders that come closer together, light that wakes, a cut that opens
		var shudder := (pow(0.5 + 0.5 * sin(t * (1.9 + 0.5 * t)), 6.0) * smoothstep(0.0, 1.5, t) + 0.5 * smoothstep(3.0, 4.0, t)) * (1.0 - smoothstep(6.4, 8.4, t))
		cocoon.rotation.x = 0.055 * shudder * sin(t * 21.0) + 0.10 * (smoothstep(4.6, 6.6, t) - smoothstep(10.2, 11.2, t)) * (1.0 + 0.2 * sin(t * 2.0))
		cocoon.rotation.z = 0.045 * shudder * sin(t * 17.0 + 1.0) + 0.05 * _ring_out(t - 10.6) * sin((t - 10.6) * 2.4)
		var heart := smoothstep(0.4, 3.6, t) * (0.72 + 0.28 * sin(t * 4.2)) * (1.0 - smoothstep(6.6, 10.4, t))
		_shell.set_shader_parameter("u_light", maxf(heart * 1.5, _embers() * (1.0 - smoothstep(2.0, 5.0, t))))
		_shell.set_shader_parameter("u_slit", smoothstep(3.1, 6.0, t))
		_rig.visible = t > 3.3
		light.visible = true
		# it climbs out, and clings to the front of what was its house
		var climb := smoothstep(4.0, 7.0, t)
		var grow := smoothstep(7.0, 11.0, t)
		var place := _hook + Vector3.DOWN * lerpf(1.95, 1.15, climb) + out * lerpf(0.05, 1.05, smoothstep(0.0, 0.75, climb))
		place += (out * 0.65 + Vector3.DOWN * 0.45) * grow + side * 0.03 * sin(t * 3.1) * climb * (1.0 - grow)
		_size = lerpf(lerpf(0.17, 0.29, climb), 0.60, grow)
		var facing := Basis(Vector3.UP, _yaw + PI) * Basis(Vector3.RIGHT, PI * 0.5 + 0.10 * sin(t * 2.3) * climb * (1.0 - grow))
		# down: a quarter turn onto its belly, half a turn round, a leaf's way
		var fall := smoothstep(0.0, 1.0, clampf((t - 10.7) / 4.0, 0.0, 1.0))
		if fall > 0.0:
			var a := place + out * 5.0 + side * 5.5 + Vector3.UP * 0.8
			var b := _berth.origin + Vector3.UP * 4.6 - side * 3.0 + out * 1.5
			place = place.bezier_interpolate(a, b, _berth.origin, fall)
			var level := Basis(Vector3.UP, _yaw + PI * (1.0 - smoothstep(0.05, 0.92, fall))) * Basis(Vector3.RIGHT, 0.5 * PI * pow(1.0 - fall, 2.6) + 0.16 * sin(fall * PI))
			level = level * Basis(Vector3.BACK, 0.30 * sin(fall * TAU))
			facing = level.slerp(_berth.basis, smoothstep(0.7, 1.0, fall))
		_size = lerpf(_size, 1.0, smoothstep(0.0, 0.8, fall))
		_open.x = lerpf(0.90 * smoothstep(7.1, 10.4, t), 1.0, smoothstep(0.0, 0.4, fall))
		_open.y = lerpf(0.86 * smoothstep(7.7, 10.8, t), 1.0, smoothstep(0.0, 0.5, fall))
		_open.z = lerpf(0.45 * smoothstep(8.9, 11.0, t), 1.0, smoothstep(0.0, 0.7, fall))
		_open.w = smoothstep(0.75, 1.0, fall)
		_middle = lerpf(1.05, 0.10, smoothstep(7.4, 10.6, t))
		glow = 0.55 * smoothstep(3.6, 5.0, t) * (1.0 - 0.78 * smoothstep(8.0, 14.0, t))
		_legs = 1.0 - smoothstep(0.02, 0.2, fall) + smoothstep(0.8, 0.95, fall)
		_look(cocoon.global_position + out * 9.0 + Vector3.DOWN * 5.0 if t < 11.0 else Vector3.INF)
		var was := global_position
		global_transform = Transform3D(facing.orthonormalized(), place)
		speed = was.distance_to(place) / maxf(delta, 0.001)
		_heading = _yaw
	_hatching = false
	_settle()


## Waits until the traveller has stepped over a wing and sat down behind the head.
func wait_for_rider() -> void:
	var p := world.player
	_seated = false
	var spot := Spot.new("ui.use.ride", 3.6)
	spot.rank = 2
	spot.position = Vector3(0, -0.4, -1.4)
	add_child(spot)
	spot.on_use = func() -> void: await _climb_on(p)
	while not _seated and is_inside_tree():
		await get_tree().process_frame
	spot.queue_free()
	mounted.emit()


## Flies along a curve with whoever sits on it. If the curve begins elsewhere it first makes its way there. The first wing beat out of
## the snow is part of the seconds.
func carry(curve: Curve3D, seconds: float, ease_in := true, ease_out := true) -> void:
	var from_snow := lying
	_solid(false)
	lying = false
	_from = global_basis
	_turned = 0.0
	_heading = global_rotation.y
	var here := global_position - _waver
	var way := curve
	if curve.sample_baked(0.0).distance_to(here) > 0.5:
		way = curve.duplicate()
		way.add_point(here, Vector3.ZERO, -global_basis.z * 5.0 + Vector3.UP * 4.0 if from_snow else -global_basis.z * 8.0, 0)
	_end = way.sample_baked(way.get_baked_length()) if ease_out else Vector3.INF
	if from_snow:
		# a long breath in: the wings go up, and then the snow flies
		_beat = -PI * 0.5
		var t := 0.0
		while t < 1.0 and is_inside_tree():
			await get_tree().process_frame
			t += get_process_delta_time()
			effort = 1.0
		seconds -= t
		_puff(1.0)
		Sound.play("moth", global_position, 2.0, 0.8)
	await follow(way, seconds, ease_in, ease_out)


## Up in a wide turn until the night has it again.
func go() -> void:
	var a := global_position - _waver
	var turn := Basis(Vector3.UP, global_rotation.y)
	await carry(Warden.path([a, a + turn * Vector3(4, 9, -18), a + turn * Vector3(26, 26, -30), a + turn * Vector3(44, 52, 4), a + turn * Vector3(16, 92, 34), a + turn * Vector3(-30, 150, 10)]), 17.0, true, false)
	_dust.emitting = false
	_snow.emitting = false
	_rig.visible = false
	set_process(false)


## ------------------------------------------------------------------ every frame

func _move(delta: float) -> void:
	_moved = true
	var f := -global_basis.z
	var flat := Vector2(f.x, f.z).length()
	_heading = lerp_angle(_heading, atan2(-f.x, -f.z), 1.0 - exp(-delta * 9.0 * flat))
	# it climbs with its breast up, not standing on its tail
	var here := Basis(Vector3.UP, _heading) * Basis(Vector3.RIGHT, asin(clampf(f.y, -1.0, 1.0)) * 0.52) * Basis(Vector3.FORWARD, bank * 0.85 + 0.07 * _loose * sin(_time * 0.83))
	if _turned < 1.0:
		_turned = minf(1.0, _turned + delta / 4.0)
		here = _from.slerp(here, smoothstep(0.0, 1.0, _turned))
	global_basis = here
	_loose = minf(1.0, _loose + delta / 5.0)
	var free := _loose * (smoothstep(0.0, 22.0, _end.distance_to(global_position)) if _end != Vector3.INF else 1.0)
	_waver = (here.x * (0.85 * sin(_time * 1.12) + 0.45 * sin(_time * 1.93 + 1.0)) + Vector3.UP * (0.55 * sin(_time * 1.47 + 2.0) + 0.30 * sin(_time * 2.61))) * free
	global_position += _waver


func _process(delta: float) -> void:
	_time += delta
	var soon := 1.0 - exp(-delta * 1.6)
	var flying := not lying and not _hatching
	if not _moved and not _hatching:
		speed = lerpf(speed, 0.0, soon)
		bank = lerpf(bank, 0.0, soon)
		effort = lerpf(effort, 0.25 if flying else 0.0, soon)
	_moved = false
	if _stir > 0.0 and not _hatching and not _rig.visible:
		_shell.set_shader_parameter("u_light", _embers())
	_flap(delta, soon, flying)
	_attend(delta)
	_slack = lerpf(_slack, bank, 1.0 - exp(-delta * 0.9))
	_trail = lerpf(_trail, smoothstep(1.0, 11.0, speed) if flying else 0.0, soon)
	_swing = lerpf(_swing, clampf(_slack * 1.3, -0.8, 0.8) + 0.12 * _trail * sin(_time * 0.7), soon)
	_wave = fmod(_wave + delta * (0.7 + 2.0 * _trail), TAU * 100.0)
	_breath = fmod(_breath + delta * (1.05 + 0.9 * effort), TAU)
	_legs = lerpf(_legs, 0.0 if flying else 1.0, soon) if not _hatching else _legs
	_weight = lerpf(_weight, 0.0, 1.0 - exp(-delta * 2.2))
	if not _hatching:
		glow = lerpf(glow, 0.10 + 0.035 * sin(_time * 0.6), soon * 0.5)
	light.light_energy = (0.25 + 2.6 * glow) * lerpf(0.15, 1.0, World.evening)
	_follow_back()
	_tell_shaders()
	_dust.emitting = flying and _rig.visible and speed > 1.0
	_dust.amount_ratio = clampf(speed / 16.0, 0.15, 1.0)
	if _snow.emitting:
		_snow_from()
	if flying and _rig.visible:
		_told -= delta
		if _told < 0.0:
			_told = randf_range(9.0, 16.0)
			Sound.play("moth", global_position, -5.0, 0.85)


func _embers() -> float:
	return _stir * (0.62 + 0.30 * sin(_time * 2.1))


## The wings: strokes that grow with the effort, spells of holding still, slow opening and closing at rest.
func _flap(delta: float, soon: float, flying: bool) -> void:
	var was := _beat
	if flying:
		_glide_in -= delta
		if _glide_in < 0.0:
			_glide_in = randf_range(2.0, 3.2) if _glide < 0.5 and effort < 0.62 else randf_range(5.0, 9.0)
			_glide = 1.0 if _glide_in < 3.3 and _glide < 0.5 else 0.0
		if effort > 0.7:
			_glide = 0.0
		_beat += delta * TAU * lerpf(0.40, 0.66, effort) * lerpf(1.0, 0.5, _glide)
		_amp = lerpf(_amp, lerpf(0.52, 0.80, effort) * lerpf(1.0, 0.14, _glide), 1.0 - exp(-delta * 2.4))
		_middle = lerpf(_middle, lerpf(0.27, 0.20, _glide), soon)
		_open.w = lerpf(_open.w, 0.0, soon)
		if fmod(was, TAU) < PI * 0.5 and fmod(_beat, TAU) >= PI * 0.5 and _amp > 0.4 and _rig.visible:
			Sound.play("gale", global_position, lerpf(-19.0, -12.0, effort), 0.62)
			if not _snow.emitting:
				_snow.emitting = true
	elif _hatching:
		_beat += delta * TAU * 0.55
		_amp = lerpf(_amp, 0.42 * smoothstep(1.5, 5.0, speed), 1.0 - exp(-delta * 2.0))
	else:
		# nobody near: it airs its wings. Somebody comes: it lays them down
		var far := world.player.global_position.distance_to(global_position) if world and world.player else 0.0
		var alone := smoothstep(11.0, 17.0, far) if not _seated else 0.0
		_beat += delta * TAU / 5.4
		_amp = lerpf(_amp, 0.018, soon)
		_middle = lerpf(_middle, 0.0, soon)
		_raise = lerpf(_raise, alone, soon * 0.6)
	_beat = fmod(_beat, TAU * 1000.0)


## Turns its head to what shines, or to where it goes; its feelers go first.
func _attend(delta: float) -> void:
	_look_in -= delta
	if _look_in < 0.0 and not _hatching:
		_look_in = randf_range(1.2, 3.4)
		_look(_brightest())
	_flick = maxf(0.0, _flick - delta * 1.8)
	if randf() < delta * 0.13:
		_flick = 1.0
	_feel = fmod(_feel + delta * (1.3 + 5.0 * _flick), TAU * 100.0)
	var want := Vector2(clampf(bank * 1.1, -0.5, 0.5), 0.0)
	if _gaze != Vector3.INF:
		var to := (_rig.global_transform.affine_inverse() * _gaze - Vector3(0, -0.05, -2.0)).normalized()
		want = Vector2(clampf(atan2(-to.x, -to.z), -0.85, 0.85), clampf(asin(to.y), -0.45, 0.55))
	want += Vector2(0.05 * sin(_time * 0.63), 0.05 * sin(_time * 0.91 + 1.0) + 0.04 * sin(_breath))
	_head = _head.lerp(want, 1.0 - exp(-delta * 2.1))
	_spread = lerpf(_spread, 0.12 if lying else -0.12 - 0.15 * _trail, 1.0 - exp(-delta * 1.2))


func _look(at: Vector3) -> void:
	_gaze = at


## The nearest light in front of it: the traveller's lantern, a kindled lamp, a beacon.
func _brightest() -> Vector3:
	if world == null:
		return Vector3.INF
	var p := world.player
	if lying and p and not _seated and p.global_position.distance_to(global_position) < 40.0:
		return p.figure.point("lantern")
	var best := Vector3.INF
	var least := 70.0
	for l: Node3D in world.lamps.values() + world.beacons.values():
		if not l.get("lit"):
			continue
		var at := l.global_position + Vector3.UP
		var d := at.distance_to(global_position)
		if d < least and (at - global_position).normalized().dot(-global_basis.z) > 0.35:
			least = d
			best = at
	return best


## The body bobs against the strokes and nods round the place where somebody sits, so that this place is the calmest of all.
func _follow_back() -> void:
	var stroke := sin(_beat + 0.42 * sin(_beat))
	var busy := _amp if not lying else 0.0
	var bob := Vector3.UP * (-0.17 * busy * stroke + (0.02 * sin(_breath) if lying else 0.0) - 0.12 * _weight)
	var nod := 0.085 * busy * cos(_beat - 0.5) + (0.008 * sin(_breath + 0.6) if lying else 0.0)
	var tip := Basis(Vector3.RIGHT, nod)
	_curl = -0.24 * busy * cos(_beat - 1.3) + 0.03 * sin(_breath) - 0.05 * _trail
	_rig.transform = Transform3D(tip.scaled(Vector3.ONE * _size), (_seat_at - tip * _seat_at) * _size + bob)
	seat.transform = Transform3D(Basis(Vector3.RIGHT, nod * 0.35), _seat_at * _size + bob)


func _tell_shaders() -> void:
	var lift := 0.0
	if not lying and not _hatching and world:
		# no stroke goes deeper than there is air below
		var room := global_position.y - world.land.y_at(global_position.x, global_position.z) + 0.2
		lift = maxf(0.0, -asin(clampf(room / 9.5, 0.0, 0.9)) - (_middle - _amp))
	var b := clampf(bank * 0.45, -0.25, 0.25)
	var air := 0.5 - 0.5 * cos(_beat)
	var fore := Vector2(_middle + lift, _middle + lift)
	var hind := fore * 0.8
	if lying or _open.w > 0.0:
		var up := _raise * air * air * 0.62
		fore = fore.lerp(Vector2(_rest.x, _rest.y) + Vector2.ONE * (up + _middle), _open.w)
		hind = hind.lerp(Vector2(_rest.z, _rest.w) + Vector2.ONE * (up * 0.72 + _middle), _open.w)
	var tail_waves := lerpf(0.02, 0.85, _trail) + 0.5 * _amp
	for m: ShaderMaterial in [_coat, _silk]:
		m.set_shader_parameter("u_tail", Vector4(_swing, _trail, _wave, tail_waves))
		m.set_shader_parameter("u_glow", glow)
	_silk.set_shader_parameter("u_beat", Vector4(_beat, 0.075, 0.55, 0.15))
	_silk.set_shader_parameter("u_wing", Vector4(fore.x, _amp * (1.0 - b), fore.y, _amp * (1.0 + b)))
	_silk.set_shader_parameter("u_hind", Vector4(hind.x, _amp * 0.74 * (1.0 - b), hind.y, _amp * 0.74 * (1.0 + b)))
	_silk.set_shader_parameter("u_open", _open)
	_coat.set_shader_parameter("u_head", Vector4(_head.x, _head.y, _spread, _feel))
	_coat.set_shader_parameter("u_body", Vector4(_curl, _slack * 0.35, sin(_breath), _legs))
	var look := Vector3(0, 0, -1)
	if _gaze != Vector3.INF:
		look = (_rig.global_transform.affine_inverse() * _gaze - Vector3(0, 0, -2.6)).normalized()
		look = Basis(Vector3.RIGHT, -_head.y) * (Basis(Vector3.UP, -_head.x) * look)
	_coat.set_shader_parameter("u_look", look)


## ------------------------------------------------------------------ the traveller

func _climb_on(p: Player) -> void:
	var hop := Node3D.new()
	hop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(hop)
	hop.global_transform = p.global_transform
	var from := hop.transform
	p.ride(hop)
	p.cam.ride_distance = 15.0
	_look(p.figure.point("head"))
	_look_in = 2.5
	_flick = 1.0
	var t := 0.0
	while t < 1.0 and is_inside_tree():
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / 1.05)
		var k := smoothstep(0.0, 1.0, t)
		var over := from.origin.lerp(seat.position, 0.62) + Vector3.UP * 1.25
		var b := from.basis.orthonormalized().slerp(seat.basis, smoothstep(0.25, 1.0, t))
		hop.transform = Transform3D(b, from.origin.lerp(over, k).lerp(over.lerp(seat.position, k), k))
	p.ride(seat)
	hop.queue_free()
	_seated = true
	_weight = 1.0
	Sound.play("step_snow", p.global_position)
	Fx.burst("snow", seat.global_position, {amount = 0.35, size = 0.7, speed = 0.5})


## ------------------------------------------------------------------ the snow it lies in

## The levellest place in front of the tree, and how it lies there.
func _find_berth(at: Vector3, yaw: float) -> Transform3D:
	var land := world.land
	var best := Vector3.ZERO
	var least := INF
	for i in 7:
		var way := Basis(Vector3.UP, yaw + (i - 3) * 0.16) * Vector3.FORWARD
		for r in range(13, 21):
			var c := at + way * r
			c.y = land.y_at(c.x, c.z)
			var cost := absf(i - 3) * 0.12 + r * 0.03
			for q: Vector3 in [Vector3(-8, 0, -1), Vector3(8, 0, -1), Vector3(-4, 0, 1), Vector3(4, 0, 1), Vector3(0, 0, -4), Vector3(0, 0, 4), Vector3(-5, 0, 6), Vector3(5, 0, 6)]:
				var w := c + Basis(Vector3.UP, yaw) * q
				cost += absf(land.y_at(w.x, w.z) - c.y)
			if cost < least:
				least = cost
				best = c
	var turn := Basis(Vector3.UP, yaw)
	var high := func(q: Vector3) -> float: return land.y_at(best.x + (turn * q).x, best.z + (turn * q).z)
	var ahead: float = atan2(high.call(Vector3(0, 0, -3)) - high.call(Vector3(0, 0, 3)), 6.0)
	var aside: float = atan2(high.call(Vector3(3, 0, 0)) - high.call(Vector3(-3, 0, 0)), 6.0)
	var lie := turn * Basis(Vector3.RIGHT, clampf(ahead, -0.25, 0.25)) * Basis(Vector3.BACK, clampf(aside, -0.25, 0.25))
	var ground := maxf(best.y, maxf(high.call(Vector3(0, 0, -2)), high.call(Vector3(0, 0, 2))) - 0.15)
	var t := Transform3D(lie, Vector3(best.x, ground + STAND, best.z))
	var into := t.affine_inverse()
	for k in 4:
		var side := 1.0 if k % 2 == 0 else -1.0
		var root := FORE if k < 2 else HIND
		var least_angle := -0.3
		for r: float in [3.5, 6.0, 8.6] if k < 2 else [2.5, 4.5, 6.0]:
			for z: float in [-1.6, 0.8] if k < 2 else [2.0, 4.5]:
				var w := t * Vector3((root.x + r) * side, 0, z)
				w.y = land.y_at(w.x, w.z) + 0.16
				least_angle = maxf(least_angle, atan2((into * w).y - root.y - 0.004 * r * r, r))
		_rest[k] = least_angle
	return t


## It has come down.
func _settle() -> void:
	global_transform = _berth
	lying = true
	_size = 1.0
	_open = Vector4.ONE
	speed = 0.0
	_seated = false
	_gaze = Vector3.INF
	_look_in = 0.6
	_puff(0.6)
	_solid(true)


## Its wings can be walked on, as soon as nobody stands where they lie.
func _solid(on: bool) -> void:
	_body_shape.set_deferred("disabled", not on)
	if not on:
		_wing_shape.set_deferred("disabled", true)
		return
	var land := world.land
	var f: PackedVector3Array = (data.shapes[0] as ConcavePolygonShape3D).get_faces()
	for i in f.size():
		var p := f[i]
		var k := (0 if p.x > 0.0 else 1) + (0 if p.z < 1.5 else 2)
		var root := FORE if k < 2 else HIND
		var r := maxf(absf(p.x) - root.x, 0.0)
		var w := global_transform * Vector3(p.x, root.y + r * sin(_rest[k]) + 0.004 * r * r, p.z)
		var bed := land.y_at(w.x, w.z)
		w.y = bed - 0.15 if p.y < -0.5 else maxf(w.y, bed + 0.08)
		f[i] = global_transform.affine_inverse() * w
	for i in range(0, f.size(), 3):
		if (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).y > 0.0:
			var q := f[i + 1]
			f[i + 1] = f[i + 2]
			f[i + 2] = q
	var s := ConcavePolygonShape3D.new()
	s.set_faces(f)
	_wing_shape.shape = s
	while lying and is_inside_tree():
		var q := to_local(world.player.global_position)
		if absf(q.x) > 10.5 or q.z < -4.0 or q.z > 8.0 or absf(q.x) < 1.6 and q.z < -1.0:
			_wing_shape.disabled = false
			return
		await get_tree().physics_frame


## ------------------------------------------------------------------ sounds, snow, dust

## What is heard and what falls while it hatches. Returns how much of it has happened.
func _tell(t: float, told: int) -> int:
	const WHEN: Array[float] = [0.5, 1.7, 2.5, 3.1, 4.4, 5.6, 7.2, 8.3, 9.3, 10.3, 10.8, 12.4]
	if told >= WHEN.size() or t < WHEN[told]:
		return told
	var here := cocoon.global_position + Vector3.DOWN * 1.6
	match told:
		0, 1, 2:
			Sound.note("n_glass", 2 + told * 2, here, -4.0)
			Fx.burst("snow", here + Vector3.UP * 1.4, {amount = 0.5, radius = 0.6, speed = 0.4, dir = Vector3.DOWN})
		3:
			Sound.play("paper", here, -8.0, 0.8)
			Fx.burst("light", here, {size = 1.6, radius = 0.7})
		4: Sound.play("moth", here, -8.0, 1.25)
		5: Fx.burst("snow", here, {amount = 0.4, radius = 0.6, speed = 0.4})
		6, 7, 8, 9:
			Sound.note("n_chime", told - 5, here, -8.0)
			Fx.burst("stars", global_position, {amount = 0.8, radius = 1.2 + 0.8 * (told - 6), speed = 0.4, size = 0.6})
		10:
			Sound.play("moth", here, 2.0, 0.9)
			Fx.burst("petals", here + Vector3.UP * 1.5, {color = PLUM, radius = 2.6, size = 1.6, speed = 0.8})
			_dust.emitting = true
			hatched.emit()
		11: Sound.play("gale", global_position, -13.0, 0.62)
	return told + 1


## Snow thrown up all round.
func _puff(strong: float) -> void:
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		var p := global_position + Vector3(cos(a) * 4.0, 0, sin(a) * 4.0)
		p.y = world.land.y_at(p.x, p.z) + 0.2
		Fx.burst("snow", p, {amount = strong, radius = 2.4, size = 2.2, speed = 1.0 + strong})
	Sound.play("step_snow", global_position, 2.0, 0.6)
	_snow_from()
	_snow.emitting = true


## The snow rises out of the ground under it, or where it is too high for that, out of the air it stirs.
func _snow_from() -> void:
	var under := world.land.y_at(global_position.x, global_position.z)
	_snow.global_position = Vector3(global_position.x, maxf(under + 0.3, global_position.y - 9.0), global_position.z)
	_snow.amount_ratio = lerpf(1.0, 0.45, smoothstep(6.0, 30.0, global_position.y - under))
	if lying:
		_snow.emitting = false


func _make_dust() -> void:
	_dust = _motes(900, 9.0, Vector2(0.018, 0.05), 0.0)
	var m: ParticleProcessMaterial = _dust.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(7.5, 0.7, 2.2)
	m.gravity = Vector3(0, -0.10, 0)
	m.initial_velocity_max = 0.7
	m.damping_max = 0.5
	_dust.position = Vector3(0, 0.3, 2.5)
	_dust.visibility_aabb = AABB(Vector3(-160, -160, -160), Vector3(320, 320, 320))
	add_child(_dust)
	_snow = _motes(320, 4.2, Vector2(0.03, 0.075), 1.0)
	m = _snow.process_material
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 8.0
	m.emission_ring_inner_radius = 1.0
	m.emission_ring_height = 0.5
	m.direction = Vector3.UP
	m.spread = 14.0
	m.initial_velocity_min = 2.5
	m.initial_velocity_max = 8.5
	m.tangential_accel_min = 1.0
	m.tangential_accel_max = 3.4
	m.damping_min = 0.8
	m.damping_max = 1.8
	m.gravity = Vector3(0, 0.4, 0)
	_snow.top_level = true
	_snow.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 70, 80))
	add_child(_snow)


func _motes(amount: int, life: float, size: Vector2, snow: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.randomness = 1.0
	p.local_coords = false
	p.fixed_fps = 0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.draw_pass_1 = Fx._quad()
	var look := _material("moth_moon_dust")
	look.render_priority = 2
	look.set_shader_parameter("u_snow", snow)
	p.material_override = look
	var m := ParticleProcessMaterial.new()
	m.spread = 180.0
	m.scale_min = size.x
	m.scale_max = size.y
	m.lifetime_randomness = 0.4
	m.color_ramp = Fx._ramp(0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.5
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.02
	m.turbulence_influence_max = 0.08
	p.process_material = m
	return p


func _make_shore() -> void:
	_wings = StaticBody3D.new()
	_wings.collision_layer = 2
	_wings.collision_mask = 0
	_wing_shape = CollisionShape3D.new()
	_wing_shape.disabled = true
	_wings.add_child(_wing_shape)
	_body_shape = CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.8
	c.height = 5.4
	_body_shape.shape = c
	_body_shape.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.1, 0.35))
	_body_shape.disabled = true
	_wings.add_child(_body_shape)
	add_child(_wings)


static func _ring_out(t: float) -> float:
	return exp(-t * 0.7) if t > 0.0 else 0.0


static func _material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % kind)
	return m
