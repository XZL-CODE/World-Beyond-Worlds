extends Node3D
## The ember road. A live coal has to be carried from shelter to shelter over the dunes; every nine seconds a wall of sand comes
## down the wind. It is heard, then seen, then felt. Behind a stone it only sings; in the open it eats at the coal. Whoever has lost
## two coals at the same place is bitten half as hard, and so is everybody past the last shelter, on the way up the rock.

signal reached(i: int)                ## the brazier of a shelter burns
signal arrived                        ## the coal is at the beacon

const WIND := Vector3(0.9703, 0, 0.2419)
const ASIDE := Vector3(-0.2419, 0, 0.9703)   ## the shelters stand beside the road, not on it
const EVERY := 9.0
const FAR := 118.0                    ## metres up the wind where the wall begins
const PACE := 32.0
const BITE := 0.36                    ## what one gust takes of the coal: it lives through two, not through three
const CARRIED := 12.0                 ## metres in one step: no legs did that
const QUIET := 58.0                   ## round the beacon the rock keeps the wind off

var world: World
var carrying := false
var heat := 0.0                       ## of the coal, 0..1
var last := 0                         ## the farthest brazier that burns; 0 is the one at the beginning
var done := false

var _hearth: Array[Vector3] = []      ## the brazier of each shelter
var _lee: Array[Vector3] = []         ## where one is safe: behind shelters and stones
var _fires: Array[Flame] = []
var _takes: Array[Spot] = []
var _end: Vector3
var _coal: Node3D
var _glow: OmniLight3D
var _ember: Flame
var _wall: MeshInstance3D
var _wall_mat: ShaderMaterial
var _t := 5.0                         ## seconds of this gust
var _front := Vector3.ZERO            ## where the wall stood as it began
var _bitten := false
var _safe := false
var _blown := 0.0
var _sting := 0.0
var _out := false
var _outs := 0                        ## how often it has gone out since the last new brazier
var _was := Vector3.INF               ## where the traveller was a step ago


## stones: [prop, place, yaw, size] to hide behind between the shelters.
func setup(w: World, stones: Array, far_as: int, over: bool) -> void:
	world = w
	last = far_as
	done = over
	_end = w.place("ember_end")
	for i in 6:
		var here := w.place("ember_start" if i == 0 else "ember_%d" % i)
		var p := here - WIND * 1.2 + ASIDE * 3.2
		p.y = w.land.y_at(p.x, p.z)
		var s := w.put("shelter", p, atan2(-WIND.x, -WIND.z))
		_lee.append(s.at("lee").origin)
		_hearth.append(s.at("brazier").origin)
		var f := Flame.new(0.85)
		f.position = _hearth[i]
		add_child(f)
		_fires.append(f)
		if i <= last or done:
			f.set_amount(1.0, 0.0)
		var take := Spot.new("sandfall.use.coal", 2.9, _take.bind(i))
		take.position = Vector3(_hearth[i].x, w.land.y_at(_hearth[i].x, _hearth[i].z), _hearth[i].z)
		take.enabled = false
		add_child(take)
		_takes.append(take)
	for q: Array in stones:
		w.put(q[0], q[1], q[2], q[3])
		var p: Vector3 = q[1] + WIND * 1.7
		_lee.append(w.land.ground(p.x, p.z))
	_make_coal()
	_make_wall()
	_offer()
	w.hush.cleared.connect(func(_id: String) -> void: _offer())


func hearth(i: int) -> Vector3:
	return _hearth[clampi(i, 0, 5)]


## Where to run to next with the coal in hand.
func next() -> Vector3:
	return _end if last >= 5 else _lee[last + 1]


## Seconds until the wall would be here, below 0 while it is over one. For whoever wants to run between two gusts.
func comes_in(p: Vector3) -> float:
	var gap := (p - _front).dot(WIND) / PACE - _t
	return gap if gap > -1.3 else gap + EVERY


## The nearest place behind something.
func lee_near(p: Vector3) -> Vector3:
	var best := _lee[0]
	for q in _lee:
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best


func hides(p: Vector3) -> bool:
	for q in _lee:
		var d := p - q
		var along := d.dot(WIND)
		if along > -2.4 and along < 4.4 and absf(d.dot(Vector3(-WIND.z, 0, WIND.x))) < 3.0 and absf(d.y) < 3.0:
			return true
	return false


func _make_coal() -> void:
	_coal = Node3D.new()
	_coal.top_level = true
	_coal.visible = false
	_coal.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_coal)
	if PropData.exists("coal"):
		_coal.add_child(Prop.make("coal", false))
	_ember = Flame.new(0.24)
	_ember.position.y = 0.10
	_coal.add_child(_ember)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.52, 0.20)
	_glow.omni_range = 6.0
	_glow.shadow_enabled = false
	_glow.position.y = 0.3
	_coal.add_child(_glow)


func _make_wall() -> void:
	var m := PlaneMesh.new()
	m.orientation = PlaneMesh.FACE_Z
	m.size = Vector2(230, 1)
	m.subdivide_width = 63
	m.subdivide_depth = 9
	var st := SurfaceTool.new()
	for k in 3:
		st.append_from(m, 0, Transform3D(Basis(), Vector3(0, k * 2.0, 0)))
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = load("res://shaders/sandfall_story_gust.gdshader")
	_wall_mat.render_priority = 3
	_wall = MeshInstance3D.new()
	_wall.mesh = st.commit()
	_wall.material_override = _wall_mat
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.custom_aabb = AABB(Vector3(-120, -60, -20), Vector3(240, 160, 40))
	_wall.rotation.y = atan2(WIND.x, WIND.z)
	_wall.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_wall.visible = false
	add_child(_wall)


func _offer() -> void:
	for i in 6:
		_takes[i].enabled = i <= last and not carrying and not done and Game.has("hush", "ember")


func _take(i: int) -> void:
	var p := world.player
	p.figure.play("pick")
	await get_tree().create_timer(0.35, false).timeout
	if not is_inside_tree():
		return
	carrying = true
	heat = 1.0
	_coal.visible = true
	_ember.set_amount(1.0, 0.4)
	Sound.play("lamp_kindle", _hearth[i])
	Fx.burst("sparks", _hearth[i], {size = 0.8})
	Game.note("story", "sandfall.coal", Vector3.INF, 0)
	_offer()


## Called every frame by the story.
func step(dt: float) -> void:
	var p := world.player
	if p == null or done:
		if _wall.visible:
			_wall.visible = false
			Sound.loop("wind_high", 0.0, self)
		return
	var at := p.global_position
	var there := carrying or _near_road(at)
	_blow(dt, at, there)
	var carried := _was.is_finite() and at.distance_to(_was) > CARRIED
	_was = at
	if not carrying:
		return
	var hand := p.figure.point("right")
	_coal.global_position = hand + p.facing() * 0.10 + Vector3.UP * 0.02
	_glow.light_energy = (0.3 + 1.7 * heat) * (0.9 + 0.1 * sin(_t * 17.0))
	if _out:
		return
	for i in range(last + 1, 6):
		if at.distance_to(_lee[i]) < 4.2:
			_light(i)
			break
	if heat < 1.0 and at.distance_to(_lee[last]) < 4.2:
		_whole(last)
	if at.distance_to(_end) < 9.0:
		_arrive()
	elif not _near_road(at) or p.mode == Player.Mode.SWIM:
		if carried:
			_lay_down()
		else:
			_go_out()


func _near_road(at: Vector3) -> bool:
	if at.distance_to(_end) < 90.0:
		return true
	for i in 5:
		var a := _hearth[i]
		var b := _hearth[i + 1]
		if Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < 46.0:
			return true
	return Geometry3D.get_closest_point_to_segment(at, _hearth[5], _end).distance_to(at) < 80.0


## The wall of sand: begins far up the wind, passes, and leaves a few quiet seconds.
func _blow(dt: float, at: Vector3, there: bool) -> void:
	_t += dt
	if _t > EVERY:
		if not there:
			_t = EVERY
			_wall.visible = false
			Sound.loop("wind_high", 0.0, self)
			return
		_t = 0.0
		_bitten = false
		_front = at - WIND * FAR
		_wall.visible = true
		Sound.play("gale", at - WIND * 40.0, -7.0, 0.62)
	if not _wall.visible:
		return
	var here := _front + WIND * PACE * _t
	_wall.global_position = Vector3(here.x, world.land.y_at(here.x, here.z), here.z)
	var gap := (at - here).dot(WIND)          # metres until it is here, below 0 once it has passed
	var life := smoothstep(0.0, 0.9, _t) * smoothstep(EVERY - 0.6, EVERY - 2.4, _t)
	var kept := at.distance_to(_end) < QUIET
	_wall_mat.set_shader_parameter("u_life", life * (smoothstep(QUIET, QUIET + 24.0, here.distance_to(_end))))
	_safe = kept or hides(at)
	var on := smoothstep(26.0, 0.0, gap) * smoothstep(-34.0, -8.0, gap) * life * (0.25 if kept else 1.0)
	_blown = lerpf(_blown, on, 1.0 - exp(-dt * 6.0))
	Sound.loop("wind_high", maxf(_blown, smoothstep(90.0, 10.0, gap) * 0.5 * life if gap > 0.0 else 0.0), self)
	_sting -= dt
	if on > 0.35 and _sting < 0.0:
		_sting = 0.16
		Fx.burst("sand", at + Vector3.UP * 1.0 - WIND * 1.5, {dir = WIND, speed = 2.6, radius = 2.4, amount = 1.0 if not _safe else 0.35})
	var p := world.player
	if on > 0.5 and not _safe:
		if p.mode != Player.Mode.RIDE and not p.held:
			p.push(WIND * dt * (9.0 if p.is_on_floor() else 5.0))
		if carrying:
			_ember.lean = Vector2(WIND.x, WIND.z) * 0.8
			if not _bitten:
				_bitten = true
				p.cam.shake(0.35, 0.8)
				_lose()
	else:
		_ember.lean = _ember.lean.lerp(Vector2.ZERO, minf(1.0, dt * 3.0))
		if carrying and on > 0.5 and _safe and not _bitten and not kept:
			_bitten = true
			Sound.note("n_chime", 3, at, -6.0)


func _lose() -> void:
	heat = maxf(0.0, heat - BITE * (0.5 if _outs > 1 or last >= 5 else 1.0))
	_ember.set_amount(0.25 + 0.75 * heat, 0.3)
	Sound.play("hurt", world.player.global_position, -6.0, 0.8)
	Fx.burst("sparks", _coal.global_position, {dir = WIND, speed = 2.0, size = 0.7})
	if heat < 0.17:
		_go_out()


## Taken away to a lamp, with the coal in hand: it stays behind, and the traveller stays where they are.
func _lay_down() -> void:
	carrying = false
	_coal.visible = false
	_offer()
	Ui.toast("sandfall.toast.out")


## Out. A breath of blank paper, and one stands at the last brazier with the next coal in reach.
func _go_out() -> void:
	if _out:
		return
	_out = true
	_outs += 1
	var p := world.player
	heat = 0.0
	_ember.set_amount(0.0, 0.3)
	Fx.burst("ink", _coal.global_position, {size = 0.6})
	Sound.play("shade_gone_1", p.global_position, -4.0)
	p.hold(true)
	await _paper(1.0, 0.7)
	if not is_inside_tree():
		return
	carrying = false
	_coal.visible = false
	var to := _lee[last]
	p.warp(world.land.ground(to.x, to.z) + Vector3.UP * 0.1, World.toward(to, _hearth[last]))
	_offer()
	_t = 1.5
	_front = to - WIND * FAR
	await _paper(0.0, 0.7)
	if not is_inside_tree():
		return
	p.hold(false)
	_out = false
	Ui.toast("sandfall.toast.eased" if _outs == 2 else "sandfall.toast.out")


func _paper(to: float, seconds: float) -> void:
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(world.post, "paper", to, seconds)
	await t.finished


func _light(i: int) -> void:
	last = i
	_outs = 0
	_fires[i].set_amount(1.0, 0.9)
	Sound.note("n_bell", i * 2, _hearth[i])
	Fx.burst("sparks", _hearth[i], {size = 1.2})
	Fx.ring(_lee[i] + Vector3.UP * 0.15, 5.0, Color(1.0, 0.6, 0.28), 1.2)
	Game.note("story", "sandfall.ember_%d" % i, _hearth[i], 10)
	_whole(i)
	reached.emit(i)


func _whole(i: int) -> void:
	if heat < 1.0:
		Sound.play("lamp_kindle", _hearth[i], -4.0)
	heat = 1.0
	_ember.set_amount(1.0, 0.5)


func _arrive() -> void:
	done = true
	carrying = false
	_wall.visible = false
	Sound.loop("wind_high", 0.0, self)
	_offer()
	arrived.emit()


## The coal leaves the hand and goes into the great hearth.
func give(to: Vector3) -> void:
	var from := _coal.global_position
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		_coal.global_position = from.lerp(to, k) + Vector3.UP * sin(PI * k) * 1.6, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	await t.finished
	_coal.visible = false


func _exit_tree() -> void:
	Sound.loop("wind_high", 0.0, self)
