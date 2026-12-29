extends CanvasLayer
## Autoload "Ui". Everything drawn over the world. Play code calls these; none of them needs to know how it looks.

signal opened(page: String)
signal closed(page: String)
signal title_chosen(what: String)    ## "continue" "new"
signal journey_chosen(world: String)  ## a world picked on the nest map
signal lamp_chosen(lamp: String)      ## a lamp picked on the map
signal prefs_changed                  ## a preference was changed; it is saved and in effect
signal steps_skipped                  ## no more step cards are wanted; Game.steps has "all"

const PAGES := {
	title = preload("res://core/ui/pages/title.gd"), menu = preload("res://core/ui/pages/menu.gd"), map = preload("res://core/ui/pages/map.gd"),
	help = preload("res://core/ui/pages/help.gd"), settings = preload("res://core/ui/pages/settings.gd"),
	picture = preload("res://core/ui/pages/picture.gd"),
}
const HANDS: Array[String] = ["use", "jump", "pulse", "menu", "map", "help", "boon", "picture", "ui_accept", "ui_cancel"]

var hud: Hud
var names: Control                    ## where the names of places stand: they are read in quiet pictures too
var speech: Speech
var verses: Verses
var slips: Slips
var gift: Gift
var page: Page                        ## the open page, or null
var elsewhere := false                ## another window has the keys

var _readout: Readout
var _waiting: Control                 ## a small lantern on blank paper
var _blank_for := 0.0
var _stack: Array[String] = []
var _quiet := false
var _holding := false
var _letting := false
var _carried: Array[String] = []      ## keys that have been down since before the hands were taken away
var _still := 0.0                     ## seconds the traveller has stood still
var _owed := 0.0                      ## seconds a level has waited for its boon
var _again := 0.0                     ## until a held direction counts again
var _last := Vector2i.ZERO
var _with := 0                        ## who had the keys in the last picture, 0 for the traveller
var _leaving := false                 ## by a menu, until the world _left is gone
var _left: World
var _opening := false                 ## the journey was chosen before the world behind the title was there
var _filled := false                  ## the whole screen has been taken once, after that it is the player's business


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Prefs.use(get_tree().root)
	hud = Hud.new()
	names = Control.new()
	names.set_anchors_preset(Control.PRESET_FULL_RECT)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.names = names
	speech = Speech.new()
	verses = Verses.new()
	slips = Slips.new()
	gift = Gift.new()
	_readout = Readout.new()
	for c: Control in [hud, names, verses, speech, gift, slips, _readout]:
		add_child(c)
	_readout.visible = Save.prefs.readout
	_waiting = Control.new()
	_waiting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting.draw.connect(_draw_waiting)
	add_child(_waiting)
	hud.visible = false
	hud.steps_skipped.connect(func() -> void: steps_skipped.emit())
	Text.changed.connect(_on_words)
	Keys.pad_lost.connect(_wait)
	Save.failed.connect(func() -> void: toast("ui.toast.unsaved"))


## The prompt for what E does now: a text key, or "" for nothing.
func hint(label: String) -> void:
	hud.hint(label)


## A conversation. who: a Folk (or null for a voice), keys: text keys, one box each. Await it.
func talk(who: Node3D, keys: Array[String]) -> void:
	await speech.talk(who, keys)


## A question at the end of a talk. Returns the index picked.
func choose(keys: Array[String]) -> int:
	return await speech.choose(keys)


## Lines of a poem over the picture, slowly in and out. Await it.
func poem(keys: Array[String], seconds := 5.0) -> void:
	await verses.poem(keys, seconds)


## The name of a place in brush letters, once there is a picture to write it on and no poem on it. under: a text key for the small line below it.
func place(key: String, under := "") -> void:
	var here := _world()
	while here and (on_paper() > 0.4 or verses.busy) and here == _world():
		await get_tree().process_frame
	if here == _world():
		hud.place(key, under)


## Which world there is now, 0 for none.
static func _world() -> int:
	return World.current.get_instance_id() if is_instance_valid(World.current) else 0


## A short line at the side: Ui.toast("isles.toast.kite"). While all is quiet it waits until it can be seen.
func toast(key: String, args := {}) -> void:
	if _quiet:
		hud.unsaid.append([key, args])
	else:
		hud.toast(key, args)


## The one goal on screen. at: where, or Vector3.INF. have/most: a count, 0 for none.
func goal(key: String, at := Vector3.INF, have := 0, most := 0) -> void:
	hud.goal(key, at, have, most)


## Offers three boons and returns the one picked. The world stands still meanwhile.
func boons(offer: Array[String]) -> String:
	get_tree().paused = true
	var id: String = await slips.offer(offer)
	get_tree().paused = _stands_still()
	return id


## Shows a new ability: its name, one line, the key to press. Await it.
func ability(id: String) -> void:
	await gift.give(id)


## One step card, on screen until step_done(): an action to draw as a key cap and a text key.
func step(id: String, action: String, key: String) -> void:
	hud.step(id, action, key)


func step_done(id: String) -> void:
	hud.step_done(id)


## title menu map picture help settings. The world stands still behind all but the title.
func open(which: String) -> void:
	if not PAGES.has(which) or (page and _stack[-1] == which):
		return
	if which != "title" and _stack.is_empty() and _away():
		return
	if which == "title":
		if _opening or (_stack.size() and _stack[0] == "title"):
			return
		_stack.clear()
		if Save.prefs.fullscreen and not _filled and not Keys.bot and not OS.has_environment("WBW_STAY"):
			Prefs.fullscreen(get_tree().root)
		_filled = true
	_stack.append(which)
	Sound.play("ui_open" if which != "map" else "ui_page")
	_show_page()
	opened.emit(which)


## Closes the open page and shows the one it was opened from.
func close() -> void:
	if _stack.is_empty():
		return
	elsewhere = false                    # whoever closes a page is here
	var was: String = _stack.pop_back()
	_show_page()
	closed.emit(was)


## Hide everything for pictures and travel between worlds. Talk, poems, names of places and pages can still be shown.
func quiet(on: bool) -> void:
	_quiet = on
	if not on:
		for t: Array in hud.unsaid:
			hud.toast(t[0], t[1])
		hud.unsaid.clear()


## ---- pages

func _show_page() -> void:
	if page:
		var old := page
		page = null
		old.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED     # a second click must not choose again
		Ink.fade(old, false, 0.22).finished.connect(old.queue_free)
	if _stack.size():
		page = PAGES[_stack[-1]].new()
		page.visible = false
		page.asked.connect(_on_asked)
		add_child(page)
		Ink.fade(page, true, 0.3)
	_readout.visible = Save.prefs.readout and not (page and _stack[-1] == "picture")
	get_tree().paused = _stands_still()


func _close_all() -> void:
	while _stack.size():
		closed.emit(_stack.pop_back())
	_show_page()


func _stands_still() -> bool:
	return slips.open or (_stack.size() > 0 and _stack[0] != "title")


func _on_asked(what: String, about: String) -> void:
	elsewhere = false                    # whoever chooses is here, too: a gamepad speaks to a window without the keys
	match what:
		"back":
			Sound.play("ui_back")
			close()
		"open": open(about)
		"prefs": _on_pref(about)
		"continue", "new":
			_opening = Main.it != null and Main.it.travelling
			_close_all()
			title_chosen.emit(what)
		"lamp":
			_close_all()
			lamp_chosen.emit(about)
		"beacon":
			_close_all()
			World.current.head_for(about)
		"journey":
			_close_all()
			_leave_world()
			journey_chosen.emit(about)
		"leave":
			Game.store()
			_close_all()
			quiet(true)
			_leave_world()
			if Main.it:
				await Main.it.cover(0.6)
				Main.it.title()
		"quit":
			if _stack[0] != "title":
				Game.store()
			depart()


## The game is closed: blank paper, until it is gone.
func depart() -> void:
	quiet(true)
	_close_all()
	Sound.still()
	Main.leave(get_tree())


func _leave_world() -> void:
	if Main.it:
		_leaving = true
		_left = Main.it.world


## Nothing that was said or asked in a world goes on in the next one.
func _forget() -> void:
	_leaving = false
	speech.drop()
	verses.drop()
	hud.forget()


func _on_pref(id: String) -> void:
	Save.write_prefs()
	Prefs.use(get_tree().root)
	_readout.visible = Save.prefs.readout
	if id == "fullscreen":
		Prefs.fullscreen(get_tree().root)
	if id == "text_size":
		get_tree().call_group("inked", "refresh")
	prefs_changed.emit()


func _on_words() -> void:
	Ink.speak(Text.lang == "zh")
	get_tree().call_group("inked", "refresh")


## On the way from one world to another. Nothing that stops the world may open then.
static func _away() -> bool:
	return Main.it != null and is_instance_valid(Main.it) and Main.it.travelling


## How much blank paper lies over the world now, 0..1: what is written on it then has to be ink.
static func on_paper() -> float:
	if Main.it == null or not is_instance_valid(Main.it):
		return 0.0
	if (Main.it._sheet and Main.it._sheet.visible) or (Main.it.travelling and Main.it.player == null):
		return 1.0
	return Main.it.world.post.paper if Main.it.world and Main.it.world.post else 0.0


## One small lantern on the blank paper, while a world is being made.
func _draw_waiting() -> void:
	var a := smoothstep(0.4, 1.4, _blank_for)
	Ink.lantern(_waiting, Vector2.ZERO, 20.0, 0.5 + 0.4 * sin(_blank_for * 2.0), Color(Ink.INK, a))
	var late := smoothstep(6.0, 8.0, _blank_for)
	if late > 0.0:
		var f := Ink.face("text")
		var s := Ink.size(25.0)
		for i in 2:
			var line := Text.t("ui.waiting.%d" % (i + 1))
			var wide := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			_waiting.draw_string(f, Vector2(-wide * 0.5, 96.0 + i * s * 1.6), line, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(Ink.INK, late * 0.9))


## ---- hands

func _process(delta: float) -> void:
	if _leaving and not is_instance_valid(_left):
		_forget()
	_blank_for = _blank_for + delta if on_paper() > 0.99 and page == null and not verses.busy else 0.0
	_waiting.visible = _blank_for > 0.0
	if _waiting.visible:
		_waiting.position = _waiting.get_viewport_rect().size * 0.5
		_waiting.queue_redraw()
	var open_world := World.current if World.current != null and is_instance_valid(World.current) else null
	var playing := open_world != null and open_world.player != null
	var away := _away()
	if playing:
		_opening = false
	var blank := open_world != null and open_world.paper > 0.5
	if blank != (Ink.light == Ink.INK):
		Ink.over(blank)
		get_tree().call_group("inked", "refresh")
	var show := playing and on_paper() < 0.4 and not _quiet and page == null and not slips.open and not gift.open and not speech.busy()
	if show != (hud.visible and hud.get_meta("on", false)):
		hud.set_meta("on", show)
		if show:
			hud.refresh()                # another journey may have been opened meanwhile
		Ink.fade(hud, show, 0.35)
	speech.visible = page == null and not slips.open
	verses.modulate.a = move_toward(verses.modulate.a, 1.0 if page == null and not slips.open else 0.0, delta * 4.0)
	names.modulate.a = move_toward(names.modulate.a, 1.0 if page == null and not slips.open and not gift.open and not speech.busy() and not verses.busy else 0.0, delta * 4.0)
	var asker := _asker()
	if asker:
		_hands(asker, delta)
	else:
		_with = 0
	if elsewhere and playing and page == null and on_paper() < 0.4:
		_wait()                          # arrived while nobody was looking
	if asker == null and playing and not away and Keys.playing() and not _holding and not _leaving:
		_shortcuts()
	_hold(asker != null)
	_offer_boon(delta, playing and not away and asker == null and not _quiet)


## Who gets the keys now.
func _asker() -> Control:
	if page:
		return page
	if slips.open:
		return slips
	if gift.open:
		return gift
	return speech if speech.busy() else null


func _hands(to: Control, delta: float) -> void:
	var by := Vector2i(int(_down("ui_right", "right")) - int(_down("ui_left", "left")), int(_down("ui_down", "back")) - int(_down("ui_up", "forward")))
	if _with != to.get_instance_id():
		# whoever was walking when this opened still holds a direction: it counts once it is pressed anew
		_with = to.get_instance_id()
		_last = by
		_again = INF
	if by != _last:
		_last = by
		_again = 0.42
		if by != Vector2i.ZERO:
			to.move(by)
	elif by != Vector2i.ZERO:
		_again -= delta
		if _again <= 0.0:
			_again = 0.11
			to.move(by)
	if to is Speech:
		if _yes() or (not speech.asking and Keys.struck("pulse")):
			to.accept()
		elif Keys.struck("menu"):
			open("menu")
		return
	if to is Page:
		var open_one := _stack[-1]
		if Keys.struck("menu") or Keys.struck("ui_cancel") or (InputMap.has_action(open_one) and Keys.struck(open_one)):
			to.back()
			return
		if open_one == "map" and ((not Keys.pad and Keys.struck("guide")) or Keys.struck("sprint") or (Keys.pad and Keys.struck("pulse"))):
			to.turn(1)
			return
	if _yes() or (to is Gift and ["pulse", "sprint", "ability", "menu"].any(func(a: String) -> bool: return Keys.struck(a))):
		to.accept()


func _yes() -> bool:
	return Keys.struck("use") or Keys.struck("jump") or Keys.struck("ui_accept")


func _down(a: String, b: String) -> bool:
	return Input.is_action_pressed(a) or Input.is_action_pressed(b)


func _shortcuts() -> void:
	if hud.has_step() and Keys.hit("help"):
		hud.skip_steps()
		return
	for p: String in ["menu", "map", "help", "picture"]:
		if Keys.hit(p):
			open(p)
			return


func _hold(on: bool) -> void:
	if _holding:
		_carried = _carried.filter(func(a: String) -> bool: return Input.is_action_pressed(a))
	if on and not _holding:
		_holding = true
		_carried = HANDS.filter(func(a: String) -> bool: return Input.is_action_pressed(a))
		Keys.hold_pointer(self, true)
	elif not on and _holding and not _letting:
		_let_go()


func _notification(what: int) -> void:
	# Spotlight takes the keys of the window, but leaves the game the foremost application
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		elsewhere = true
		if not Keys.bot:
			Keys.drop()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE       # between two worlds no page would set it free
		_wait.call_deferred()            # while the tree passes this on, nothing can be added to it
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		elsewhere = false
		if not Keys.bot and Keys.playing():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Someone looks at another window, or the gamepad is gone: the journey waits, in the middle of a talk or a flight too.
func _wait() -> void:
	var there := Main.it != null and is_instance_valid(Main.it) and Main.it.player != null and not Main.it.travelling
	if there and not Keys.bot and not _leaving and page == null and not slips.open and not gift.open:
		open("menu")


## Gives the hands back only when the key that ended a talk or a page is up again, so it does nothing else. One that was held all
## the while does not count: it may keep an umbrella open. Not for ever: should the engine ever miss that a key came up, the
## traveller would never move again.
func _let_go() -> void:
	_letting = true
	await get_tree().physics_frame
	var most := 3.0
	while most > 0.0 and HANDS.any(func(a: String) -> bool: return Input.is_action_pressed(a) and not _carried.has(a)):
		await get_tree().process_frame
		most -= get_process_delta_time()
	await get_tree().physics_frame
	await get_tree().process_frame
	_letting = false
	if _asker() == null:
		_holding = false
		Keys.hold_pointer(self, false)


## A level waits for its boon: a small mark, and the slips on B, or by themselves once the traveller has stood still for a while.
func _offer_boon(delta: float, free: bool) -> void:
	var may := free and Game.waiting > 0 and Keys.playing()
	hud.boon_mark(may)
	if not may:
		_still = 0.0
		_owed = _owed if Game.waiting > 0 else 0.0
		return
	_owed += delta
	var p := World.current.player
	var calm := p.mode == Player.Mode.WALK and not p.held and not _in_danger(p)
	_still = _still + delta if calm and p.velocity.length() < 0.2 and not verses.busy and (_owed > 40.0 or not hud.has_step()) else 0.0
	if calm and Keys.hit("boon") or _still > 3.0:
		_still = 0.0
		var id := await boons(Game.offer())
		Game.add_boon(id)


func _in_danger(p: Player) -> bool:
	return Shade.all.any(func(s: Shade) -> bool: return s.global_position.distance_to(p.global_position) < 22.0)
