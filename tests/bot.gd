extends Node
## Plays the real game with its own keys and knows only what a newcomer sees: the goal on screen, the cards, the prompts,
## and the way the wisp would show. Riddles that take thought are solved by tests/plays/<world>.gd.
##   var bot := Bot.new();  bot.main = main;  add_child(bot)      then read bot.log, bot.stuck and bot.clock
## bot.clumsy = 0.2 gives it human hands: all it does comes so many seconds late, the mouse has its pace and never rests quite on the
## mark, and a key of the keyboard is either down or up. It also looks where people look: some steps ahead, not at its feet.
## What only works for a perfect player comes to light that way.
## bot.mouse = false: such a person has no mouse at hand and looks about with the arrow keys.

signal goal_met(text: String, seconds: float)

const Riddles := "res://tests/plays/%s.gd"
const PATIENCE := 240.0               ## game seconds without coming nearer before a goal counts as unclear: some ways lead round a whole canyon

var main: Main
var clock := 0.0                      ## seconds of the game played
var log: Array[String] = []
var stuck := ""                       ## why it gave up, "" while all is well
var talk := true                      ## print as it goes
var goal := ""
var goal_at := Vector3.INF
var clumsy := 0.0
var mouse := true

var _since := 0.0                     ## when this goal came
var _left := INF                     ## the least that was ever left of the way
var _near := INF                      ## the nearest it has been to it
var _had: Variant = 0                 ## how many of several it had
var _calm := 0.0                      ## seconds since it last came nearer
var _keys: Dictionary = {}            ## action -> seconds until it is let go
var _rest: Dictionary = {}            ## action -> seconds before it may be pressed again
var _path := PackedVector3Array()
var _mark := Vector3.INF              ## where it was a moment ago
var _beat := 0.0
var _at := 0
var _fresh := 0.0
var _was := Vector3.INF
var _jam := 0.0
var _under := 0.0                     ## seconds of flying against the underside of something,
var _under_at := Vector3.ZERO
var _round: Array[Vector3] = []       ## and the way out from under it and up beside it
var _round_for := 0.0
var _drop := 0.0                      ## seconds of falling clear of a wall it has let go of, towards something further down
var _hung := 0.0                      ## seconds on a wall without getting on, and where
var _hung_at := Vector3.ZERO
var _side := 0.0
var _side_for := 0.0
var _again := 0                       ## how often in a row it was held up at the same place
var _stood := Vector3.INF
var _talked := 0.0
var _who: Player
var _riddle: Object
var _riddle_of := ""
var _aim := INF                       ## where the eyes want the camera to look, for clumsy hands
var _tilt := INF                      ## and how far up or down
var _late: Array[Array] = []          ## [when, move, aim, tilt]: what the hands have been told and not yet done
var _held := 0.0                     ## seconds the traveller has been held
var _late_keys: Array[Array] = []     ## [when, action, down]
var _by_eye := 0.0                    ## seconds for which it goes without a way, straight at what it sees


func _ready() -> void:
	Keys.bot = true
	process_physics_priority = -100
	process_mode = Node.PROCESS_MODE_ALWAYS       # boons and pages pause the world, not the hands


## Presses a key for so long, unless it was pressed a moment ago.
func press(action: String, secs := 0.05, again := 0.3) -> void:
	if _keys.has(action) or _rest.has(action):
		return
	_finger(action, true)
	_keys[action] = secs
	_rest[action] = secs + again


func hold(action: String) -> void:
	if not (clumsy > 0.0 and _keys.has(action)):
		_finger(action, true)
	_keys[action] = 0.05
	_rest[action] = 0.1


func say(line: String) -> void:
	log.append("%7.1f s  %s" % [clock, line])
	if talk:
		print(log[-1])


func _finger(action: String, down: bool) -> void:
	if clumsy > 0.0:
		_late_keys.append([clock + clumsy, action, down])
	elif down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _physics_process(delta: float) -> void:
	if clumsy <= 0.0:
		_think(delta)
		return
	_aim = INF
	_tilt = INF
	_think(delta)
	_late.append([clock + clumsy, Keys.bot_move, _aim, _tilt])
	while _late_keys.size() and _late_keys[0][0] <= clock:
		var k: Array = _late_keys.pop_front()
		if k[2]:
			Input.action_press(k[1])
		else:
			Input.action_release(k[1])
	while _late.size() > 1 and _late[1][0] <= clock:
		_late.pop_front()
	var p := main.player
	if _late[0][0] > clock or p == null:
		Keys.bot_move = Vector2.ZERO
		return
	var v: Vector2 = _late[0][1]
	var beat := fmod(clock, 0.4) / 0.4       # slowly is a key tapped again and again
	Keys.bot_move = Vector2(signf(v.x) if absf(v.x) > beat + 0.02 else 0.0, signf(v.y) if absf(v.y) > beat + 0.02 else 0.0).limit_length(1.0)
	if is_finite(_late[0][2]):
		var off := angle_difference(p.cam.yaw, _late[0][2] + 0.05 * sin(clock * 1.7) + 0.03 * sin(clock * 4.1))
		if mouse:
			p.cam.yaw += clampf(off * 8.0, -6.0, 6.0) * delta
		elif absf(off) > 0.1:
			p.cam.yaw += signf(off) * 2.2 * delta
	if is_finite(_late[0][3]):
		var up: float = _late[0][3] + 0.04 * sin(clock * 1.3) + 0.03 * sin(clock * 3.7) - p.cam.pitch
		if mouse:
			p.cam.pitch += clampf(up * 6.0, -4.0, 4.0) * delta
		elif absf(up) > 0.1:
			p.cam.pitch += signf(up) * 2.2 * delta


func _think(delta: float) -> void:
	clock += delta
	if OS.has_environment("WBW_TICK") and fmod(clock, 1.0) < delta:
		print("%.0f s played, %d ms real, objects %d, nodes %d, physics %.1f ms, process %.1f ms" % [clock, Time.get_ticks_msec(), Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	for a: String in _keys.keys():
		_keys[a] -= delta
		if _keys[a] <= 0.0:
			_finger(a, false)
			_keys.erase(a)
	for a: String in _rest.keys():
		_rest[a] -= delta
		if _rest[a] <= 0.0:
			_rest.erase(a)
	Keys.bot_move = Vector2.ZERO
	var w := main.world
	var p := main.player
	if w == null or not is_instance_valid(w) or p == null or stuck != "":
		return
	if p != _who:
		_who = p
		p.fainted.connect(func() -> void: say("FAINTED at %.1v, %d shades within 30 m" % [p.global_position, Shade.all.filter(func(s: Shade) -> bool: return s.global_position.distance_to(p.global_position) < 30.0).size()]))
	if Ui.speech.busy() or Ui.gift.open or Ui.slips.open or Ui.page:
		_talked += delta
		if _talked > 20.0 and fmod(_talked, 20.0) < delta:
			say("  ... still in a talk or on a page: speech %s, gift %s, slips %s, page %s" % [Ui.speech.busy(), Ui.gift.open, Ui.slips.open, Ui.page])
		press("use" if Ui.page == null else "menu", 0.05, 0.25)
		_calm = 0.0
		return
	_talked = 0.0
	_held = _held + delta if p.held else 0.0
	_watch(w, p, delta)
	if p.held:
		return
	if _danger(p):
		return
	if Game.waiting > 0 and p.mode == Player.Mode.WALK and p.is_on_floor() and not Ui._in_danger(p):
		press("boon", 0.05, 0.8)
		return
	if _card(p) or _hangs(p, delta):
		return
	if _riddle_of != w.id:
		_riddle_of = w.id
		_riddle = load(Riddles % w.id).new() if ResourceLoader.exists(Riddles % w.id) else null
	if _riddle and _riddle.help(self, w, p, goal):
		return
	if goal_at.is_finite():
		go(p, w, goal_at, delta)


## Keeps the time each goal takes, and gives up when it leads nowhere.
func _watch(w: World, p: Player, delta: float) -> void:
	var g := w.current_goal()
	var text: String = g.get("text", "")
	if text != goal:
		if goal != "":
			say("done  %-28s %5.1f s" % [goal, clock - _since])
			goal_met.emit(goal, clock - _since)
		goal = text
		_since = clock
		_near = INF
		_left = INF
		_calm = 0.0
		_fresh = 0.0
	goal_at = w.goal_end(g) if text != "" else Vector3.INF
	var got: Variant = g.get("have", 0)
	if got is Callable:
		got = got.call()
	if got != _had:                    # one of several is done: the next one begins anew
		_had = got
		_near = INF
		_left = INF
		_calm = 0.0
	var far := p.global_position.distance_to(goal_at) if goal_at.is_finite() else INF
	_calm += delta
	if far < _near - 0.5:
		_near = far
		_calm = 0.0
	# the way there may lead round a whole canyon: what is left of it counts as well, but only the least there ever was
	if _path.size() > 1 and _at > 0:
		var left := 0.0
		for i in range(_at, _path.size()):
			left += _path[i].distance_to(_path[i - 1])
		if left < _left - 5.0:
			_left = left
			_calm = 0.0
	if _calm > 15.0 and fmod(_calm, 15.0) < delta:
		say("  ... %s at %.1v, %.1f m from it, %s%s%s" % [goal, p.global_position, far, Player.STATES[p.mode], ", held" if p.held else "", ", offered " + p.spot.label if p.spot else ""])
		if _calm > 40.0:
			say("      " + _state(p))
		if _riddle and _riddle.has_method("about"):
			say("      " + _riddle.about(w, p))
	if _calm > PATIENCE:
		stuck = "%s: %.0f s without coming nearer than %.1f m; standing at %.1v, goal at %.1v, %s" % [goal, _calm, _near, p.global_position, goal_at, Player.STATES[p.mode]]
		say("STUCK " + stuck)
		say("      its way: %s, now at %d of %s, floor there %.1f, speed %.1v" % ["none" if _path.is_empty() else "%d points" % _path.size(), _at, _path.slice(maxi(_at - 1, 0), _at + 5), w.way.floor_at(p.global_position.x, p.global_position.z), p.velocity])
		say("      hands: %s" % ", ".join(_why_still(p)))


## What may keep the traveller from moving.
## What a look at the traveller would show, for a place where nothing moves any more.
func _state(p: Player) -> String:
	var shades := Shade.all.filter(func(s: Shade) -> bool: return s.global_position.distance_to(p.global_position) < 15.0).map(
			func(s: Shade) -> String: return "%s at %.1v life %d%s" % [Shade.Does.keys()[s.does], s.global_position, s.life, "" if s.visible else " asleep"])
	return "keys %.1v %s, jam %.1f, aside %.1f, again %d, path %d of %d, way %.1f; card %s, boons %d, lantern %.1f, climb %.2f, wedged %.2f, out %s; touches %d; shades %s" % [Keys.bot_move, _keys, _jam, _side_for, _again,
			_at, _path.size(), _fresh, Ui.hud._step_id if Ui.hud.has_step() else "none", Game.waiting, p.lantern, p._climb, p._wedged, p._out, p.get_slide_collision_count(), shades]


func _why_still(p: Player) -> Array[String]:
	var out: Array[String] = []
	if p.held:
		out.append("held for %.1f s" % _held)
	if get_tree().paused:
		out.append("the world stands still")
	if main.travelling:
		out.append("between worlds")
	if not Keys.playing():
		out.append("the keys are elsewhere")
	if Ui._quiet:
		out.append("the screen is quiet")
	if p.cam._taken > 0.0:
		out.append("the camera is taken")
	if Ui.verses.busy:
		out.append("a poem")
	for s in Spot.all:
		if s.busy:
			out.append("%s is being used" % s.label)
	return out if out else ["free"] as Array[String]


## On a wall and getting nowhere, under a ledge or a wheel: whoever plays leaps off backwards and tries another way.
func _hangs(p: Player, delta: float) -> bool:
	_hung = _hung + delta if p.mode == Player.Mode.CLIMB and p.global_position.distance_to(_hung_at) < 0.5 else 0.0
	if _hung == 0.0:
		_hung_at = p.global_position
	if _hung < 2.0:
		return false
	Keys.bot_move = Vector2(0, -1)
	press("jump", 0.1, 0.5)
	return true


## Shades: stand and let out the light.
func _danger(p: Player) -> bool:
	var near := 0
	var close := INF
	for s in Shade.all:
		var d := s.global_position.distance_to(p.global_position)
		close = minf(close, d)
		if d < Game.pulse_reach() * 1.4:
			near += 1
	if near == 0 or p.lantern <= 0.0:
		return false
	if close < Game.pulse_reach() * 0.9 or near > 1:
		press("pulse", 0.05 if close < 2.5 else 0.9, 0.15)
	return close < 3.0


## Does what a card on the screen says.
func _card(p: Player) -> bool:
	if not Ui.hud.has_step():
		return false
	match Ui.hud._step_id:
		"look": Keys.bot_look = Vector2(0.03, 0)
		"jump": press("jump", 0.12, 0.1)
		"sprint": press("sprint", 0.5, 0.5)
		"pulse", "charge": press("pulse", 0.9, 0.5)
		"guide": press("guide", 0.05, 1.5)
		"map":
			if p.is_on_floor():
				press("map", 0.05, 1.5)
			return true
	return false


## ------------------------------------------------------------------ getting there

func go(p: Player, w: World, to: Vector3, delta: float) -> void:
	if p.mode == Player.Mode.RIDE:
		_steer(p, w, to)
		return
	if p.spot and p.spot.label not in ["ui.use.rest", "ui.use.open", "ui.use.close", "clockmoon.use.sit"] and (p.spot.label == "ui.use.talk" or w.current_goal().get("text") not in ["ui.goal.back", "ui.goal.folk"]) and (p.spot.global_position.distance_to(to) < 6.0 or p.spot.label in ["ui.use.kindle", "ui.use.look"]):
		press("use", 0.05, 0.6)
		return
	if _drop > 0.0:
		_drop -= delta
		if p.mode == Player.Mode.AIR and not p.is_on_floor():
			return
	var here := p.global_position
	var over := here.y - maxf(w.way.floor_at(here.x, here.z), 0.0)
	if over > 8.0 and (here.y > to.y + 4.0 or _flat(to - here).length() > 60.0) and Game.can("glide") and not _stairs(w, here):
		_leap_off(p, to)
		return
	if Game.can("fly") and fmod(_calm, 50.0) > 25.0 and here.distance_to(to) > 14.0:
		# long enough on foot: whoever has wings goes there through the air
		if p.mode == Player.Mode.CLIMB:
			Keys.bot_move = Vector2(0, -1)
			press("jump")
		else:
			_fly_to(p, to + Vector3.UP * (10.0 if _flat(to - here).length() > 10.0 else 0.0))
		return
	_fresh -= delta
	if _fresh <= 0.0 or _path.is_empty():
		_path = w.way.find(p.global_position, to)
		_at = 0
		_fresh = 4.0
	if _path.is_empty():
		_walk_towards(p, to, delta)        # no way is known: straight on, as a person would
		return
	if p.mode in [Player.Mode.GLIDE, Player.Mode.FLY, Player.Mode.AIR] and p.global_position.y > to.y + 0.5 and to.y > w.way.floor_at(to.x, to.z) + Way.HIGH:
		_float_to(p, to)
		return
	var lift := w.way.lift_to(to) if to.y > w.way.floor_at(to.x, to.z) + Way.HIGH and _stairs(w, to) == false else []
	if lift.size() and Game.can("fly") and (_flat(to - here).length() < 90.0 or not p.is_on_floor()):
		_fly_to(p, to)
		return
	if lift.size() and Vector2(p.global_position.x - lift[0].x, p.global_position.z - lift[0].z).length() < 3.0:
		_rise(p, lift[0])
		return
	while _at < _path.size() - 1 and _flat(_path[_at] - p.global_position).length() < (1.6 if clumsy > 0.0 else 1.3) and _path[_at].y - p.global_position.y < 3.0:
		_at += 1
	if _path[_at].y - here.y > 3.0 and _flat(_path[_at] - here).length() < 3.0:
		for l: Array in w.way._lifts:      # the way goes straight up here: in the air that rises
			if _flat(l[0] - _path[_at]).length() < 1.0:
				_rise(p, l[0])
				return
	if clumsy > 0.0:
		_look_ahead(w, p)
		_by_eye -= delta
		if _by_eye <= 0.0 and _flat(_path[-1] - here).length() < 2.0 and _flat(to - here).length() > 12.0:
			_by_eye = 3.0                  # the way it knows ends among rocks, far from the goal
		if _by_eye > 0.0:
			_walk_towards(p, to, delta)
			press("jump", 0.25, 0.6)
			return
	var over_there := _flat(_path[_at] - p.global_position).length() < 0.8 and _flat(to - p.global_position).length() > 2.0
	_walk_towards(p, to if _at == _path.size() - 1 and over_there else _path[_at], delta)


## Nobody walks from pebble to pebble, nor turns back for a bend that was cut: a person makes for the farthest place ahead that lies open.
func _look_ahead(w: World, p: Player) -> void:
	if p.mode != Player.Mode.WALK or _side_for > 0.0 or Engine.get_physics_frames() % 6:
		return
	var here := p.global_position
	var k := _at
	for i in range(_at + 1, mini(_at + 14, _path.size())):
		if absf(_path[i].y - here.y) < 2.5 and _flat(_path[i] - here).length() < _flat(_path[k] - here).length() - 0.01:
			k = i
	if k < _path.size() - 1 and _flat(_path[k] - here).length() < 1.6:
		k += 1
	for i in range(k + 1, mini(k + 14, _path.size())):
		if _flat(_path[i] - here).length() > 9.0 or not _open(w, p, _path[i]):
			break
		k = i
	_at = k


## Is there a straight walk from here to there: nothing in between, and no edge or step?
func _open(w: World, p: Player, to: Vector3) -> bool:
	var here := p.global_position
	var y := here.y
	for i in range(1, 7):
		var q := here.lerp(to, i / 6.0)
		var ground := w.way.floor_at(q.x, q.z)
		if absf(ground - y) > 0.9 * maxf(1.0, _flat(to - here).length() / 6.0):
			return false
		y = ground
	var side := _flat(to - here).normalized().cross(Vector3.UP) * 0.4
	for s: Vector3 in [-side, side]:
		var ray := PhysicsRayQueryParameters3D.create(here + s + Vector3.UP * 0.8, to + s + Vector3.UP * 0.8, 3, [p.get_rid()])
		if p.get_world_3d().direct_space_state.intersect_ray(ray):
			return false
	return true


func _stairs(w: World, to: Vector3) -> bool:
	return w.way._climbs.any(func(c: PackedVector3Array) -> bool: return c[c.size() - 1].distance_to(to) < 9.0)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func turn(p: Player, way: Vector3, quick := 0.18) -> void:
	if clumsy > 0.0:
		_aim = atan2(-way.x, -way.z)
		return
	p.cam.yaw = lerp_angle(p.cam.yaw, atan2(-way.x, -way.z), quick)


## Up and down.
func tilt(p: Player, pitch: float, quick := 0.18) -> void:
	if clumsy > 0.0:
		_tilt = pitch
		return
	p.cam.pitch = lerpf(p.cam.pitch, pitch, quick)


func _walk_towards(p: Player, at: Vector3, delta: float) -> void:
	var way := _flat(at - p.global_position)
	turn(p, way)
	if p.mode == Player.Mode.CLIMB and at.y < p.global_position.y + 1.0:
		# took hold of something beside the way: off it again, and look for the way from down there
		Keys.bot_move = Vector2.ZERO
		press("use")
		_fresh = 0.0
		_side = 1.0 if randf() < 0.5 else -1.0
		_side_for = 1.0
		if at.y < p.global_position.y - 2.5:
			_drop = 0.9
		return
	if _side_for > 0.0:
		_side_for -= delta
		# caught at the same place again: a step back first, as out of a corner between two trunks
		Keys.bot_move = Vector2(_side * 0.4, -1.0) if _again > 1 and _side_for > 1.2 else Vector2(_side, 0.4)
	else:
		Keys.bot_move = Vector2(0, clampf(way.length() / 0.6, 0.3, 1.0))
	if _path.size() - _at > 4 and way.length() > 1.0:
		hold("sprint")
	# held up: jump, then step aside, then think again
	if _was.is_finite():
		_jam = _jam + delta if _flat(p.global_position - _was).length() < 0.02 else maxf(0.0, _jam - delta * 2.0)
	_was = p.global_position
	# up a slope and down again, up and down again: that is not getting on either
	_beat += delta
	if _beat > 3.0:
		if p.global_position.distance_to(_mark) < 2.0 and way.length() > 0.3:
			_jam = 1.0
		_beat = 0.0
		_mark = p.global_position
	if _jam > 0.5:
		press("jump", 0.25, 0.4)
	if _jam > 1.4:
		_jam = 0.0
		_aside(p)


## A step to the side, and then think again. Caught at the same place once more, one goes round it in a wider bow.
func _aside(p: Player) -> void:
	_fresh = 0.0
	_side = 1.0 if randf() < 0.5 else -1.0
	_again = mini(_again + 1, 3) if p.global_position.distance_to(_stood) < 3.0 else 0
	_stood = p.global_position
	_side_for = 0.9 + 0.7 * _again


## In rising air: leap, open the umbrella, stay in the middle.
func _rise(p: Player, foot: Vector3) -> void:
	if p.is_on_floor():
		press("jump", 0.3, 0.2)
		return
	hold("jump")
	var d := _flat(foot - p.global_position)
	if d.length() > 1.0:
		turn(p, d, 0.1)
		Keys.bot_move = Vector2(0, 0.6)


## With wings: up from the ground, and then where one looks.
func _fly_to(p: Player, to: Vector3) -> void:
	if p.is_on_floor():
		_round.clear()
		press("jump", 0.3, 0.2)
		return
	var secs := get_physics_process_delta_time()
	var here := p.global_position
	_under += secs
	if here.distance_to(_under_at) > 0.6 or to.y < here.y + 1.0:
		_under = 0.0
		_under_at = here
	if _under > 0.8:
		_under = 0.0
		_round_for = 6.0
		var away := _flat(here - to)
		away = (away if away.length() > 0.3 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)).normalized() * 7.0
		_round = [here + away - Vector3.UP * 1.6, Vector3(here.x + away.x, to.y + 2.0, here.z + away.z)]
	_round_for -= secs
	if _round_for <= 0.0:
		_round.clear()
	elif _round.size() and here.distance_to(_round[0] + Vector3.UP * 1.6) < 1.5:
		_round.remove_at(0)
	if _round.size():
		to = _round[0]
	var d := to + Vector3.UP * 1.6 - here
	turn(p, _flat(d), 0.15)
	tilt(p, atan2(d.y, _flat(d).length()), 0.15)
	if d.length() > 1.2:
		hold("jump")
	Keys.bot_move = Vector2(0, clampf(d.length() / 8.0, 0.15, 1.0))


## Standing on something high without a stair: run off it and open the umbrella.
func _leap_off(p: Player, to: Vector3) -> void:
	var d := _flat(to - p.global_position)
	turn(p, d, 0.12)
	Keys.bot_move = Vector2(0, 1.0)
	if not p.is_on_floor() and not Game.can("fly"):      # wings would carry one up and up
		hold("jump")
	elif p.velocity.length() < 1.0:
		press("jump", 0.25, 0.6)


func _float_to(p: Player, to: Vector3) -> void:
	var d := _flat(to - p.global_position)
	if Game.can("fly"):
		if d.length() > 1.6:
			_fly_to(p, to)
		return                              # over it: let go
	turn(p, d, 0.12)
	if d.length() > 1.8 or p.global_position.y < to.y + 1.5:
		hold("jump")
	Keys.bot_move = Vector2(0, 1.0 if d.length() > 12.0 else -0.4)


func _steer(p: Player, w: World, to: Vector3) -> void:
	var b: Boat = w.get("boat")
	if b == null:
		return
	var rings: Rings = w.get("rings")
	if rings and rings.running:
		to = (rings.global_transform * rings._at[rings.next]).origin
	else:
		var l := w.way.lift_to(to) if to.y > Way.HIGH else []
		if l.size():
			to = l[0]
	_fresh -= 1.0 / 60.0
	if _fresh <= 0.0 or _path.is_empty():
		_path = w.way.sail(b.global_position, to)
		_at = 0
		_fresh = 4.0
	while _at < _path.size() - 1 and _flat(_path[_at] - b.global_position).length() < (14.0 if clumsy > 0.0 else 6.0):      # a boat needs room to turn
		_at += 1
	var d := _flat((_path[_at] if _path.size() else to) - b.global_position)
	var off := wrapf(atan2(-d.x, -d.z) - b._yaw, -PI, PI)
	Keys.bot_move = Vector2(clampf(-off * 2.0, -1.0, 1.0), 1.0 if absf(off) < 1.2 else 0.25)
	# aground: back off with the helm over
	_jam = _jam + 1.0 / 60.0 if absf(b.speed) < 0.7 and _side_for <= 0.0 else 0.0
	if _jam > 2.0:
		_side_for = 2.6
	if _side_for > 0.0:
		_side_for -= 1.0 / 60.0
		Keys.bot_move = Vector2(clampf(off * 2.0, -1.0, 1.0), -1.0)
	if (rings == null or not rings.running) and _flat(to - b.global_position).length() < 60.0 and b._shore.is_finite():
		press("use", 0.05, 0.8)
