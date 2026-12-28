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
}
const HANDS: Array[String] = ["use", "jump", "pulse", "menu", "map", "help", "boon", "ui_accept", "ui_cancel"]

var hud: Hud
var speech: Speech
var verses: Verses
var slips: Slips
var gift: Gift
var page: Page                        ## the open page, or null

var _readout: Readout
var _cover: Control                   ## blank paper while a world is being made
var _stack: Array[String] = []
var _quiet := false
var _holding := false
var _letting := false
var _still := 0.0                     ## seconds the traveller has stood still
var _again := 0.0                     ## until a held direction counts again
var _last := Vector2i.ZERO


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_boon_key()
	Prefs.use(get_tree().root)
	hud = Hud.new()
	speech = Speech.new()
	verses = Verses.new()
	slips = Slips.new()
	gift = Gift.new()
	_readout = Readout.new()
	for c: Control in [hud, verses, speech, gift, slips, _readout]:
		add_child(c)
	_readout.visible = Save.prefs.readout
	hud.visible = false
	hud.steps_skipped.connect(func() -> void: steps_skipped.emit())
	Text.changed.connect(_on_words)
	get_tree().root.size_changed.connect(func() -> void: Prefs.quality(get_tree().root))


func _add_boon_key() -> void:
	InputMap.add_action("boon")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_B
	InputMap.action_add_event("boon", k)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	InputMap.action_add_event("boon", b)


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


## The name of a place in brush letters. under: a text key for the small line below it.
func place(key: String, under := "") -> void:
	hud.place(key, under)


## A short line at the side: Ui.toast("isles.toast.kite").
func toast(key: String, args := {}) -> void:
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


## title menu map help settings. The world stands still behind menu, map, help and settings.
func open(which: String) -> void:
	if not PAGES.has(which) or (page and _stack[-1] == which):
		return
	if which == "title":
		_stack.clear()
	_stack.append(which)
	Sound.play("ui_open" if which != "map" else "ui_page")
	_show_page()
	opened.emit(which)


## Closes the open page and shows the one it was opened from.
func close() -> void:
	if _stack.is_empty():
		return
	var was: String = _stack.pop_back()
	_show_page()
	closed.emit(was)


## Hide everything for pictures and travel between worlds. Talk, poems, names of places and pages can still be shown.
func quiet(on: bool) -> void:
	_quiet = on
	if not on:
		_uncover()


## ---- pages

func _show_page() -> void:
	if page:
		var old := page
		page = null
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Ink.fade(old, false, 0.22).finished.connect(old.queue_free)
	if _stack.size():
		page = PAGES[_stack[-1]].new()
		page.visible = false
		page.asked.connect(_on_asked)
		add_child(page)
		Ink.fade(page, true, 0.3)
		if _stack[-1] == "title":
			_uncover()
	get_tree().paused = _stands_still()


func _close_all() -> void:
	while _stack.size():
		closed.emit(_stack.pop_back())
	_show_page()


func _stands_still() -> bool:
	return slips.open or (_stack.size() > 0 and _stack[0] != "title")


func _on_asked(what: String, about: String) -> void:
	match what:
		"back":
			Sound.play("ui_back")
			close()
		"open": open(about)
		"prefs": _on_pref(about)
		"continue", "new":
			_close_all()
			if what == "new":
				await _cover_up()
			title_chosen.emit(what)
		"lamp":
			_close_all()
			lamp_chosen.emit(about)
		"journey":
			_close_all()
			journey_chosen.emit(about)
		"leave":
			Game.store()
			await _cover_up()
			_close_all()
			quiet(true)
			if Main.it:
				Main.it.title()
		"quit":
			if _stack[0] != "title":
				Game.store()
			get_tree().quit()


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


## ---- blank paper with one small lantern, while there is nothing to see yet

func _cover_up() -> void:
	if _cover:
		return
	_cover = Control.new()
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	add_child(_cover)
	var s := Sheet.make(Vector4.ZERO)
	_cover.add_child(s)
	s.cover(Rect2(Vector2.ZERO, _cover.get_viewport_rect().size))
	var l := Control.new()
	_cover.add_child(l)
	l.position = _cover.get_viewport_rect().size * 0.5
	l.draw.connect(func() -> void: Ink.lantern(l, Vector2.ZERO, 22.0, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.002), Ink.INK))
	l.set_meta("lantern", true)
	await Ink.fade(_cover, true, 0.4).finished


func _uncover() -> void:
	if _cover:
		var c := _cover
		_cover = null
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Ink.fade(c, false, 0.9).finished.connect(c.queue_free)


## ---- hands

func _process(delta: float) -> void:
	if _cover:
		for c in _cover.get_children():
			if c.has_meta("lantern"):
				c.queue_redraw()
	elif page == null and Main.it and Main.it.world == null and not OS.has_environment("WBW_STAY"):
		# the very first moment of the game
		if Save.prefs.fullscreen:
			Prefs.fullscreen(get_tree().root)
		_cover_up()
	var playing := World.current != null and is_instance_valid(World.current) and World.current.player != null
	var show := playing and not _quiet and page == null and not slips.open and not gift.open and not speech.busy()
	if show != (hud.visible and hud.get_meta("on", false)):
		hud.set_meta("on", show)
		Ink.fade(hud, show, 0.35)
	speech.visible = page == null and not slips.open
	verses.modulate.a = move_toward(verses.modulate.a, 1.0 if page == null and not slips.open else 0.0, delta * 4.0)
	var asker := _asker()
	if asker:
		_hands(asker, delta)
	elif playing and Keys.playing() and not _holding:
		_shortcuts()
	_hold(asker != null)
	_offer_boon(delta, playing and asker == null and not _quiet)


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
		if _yes() or (not speech.asking and Input.is_action_just_pressed("pulse")):
			to.accept()
		elif Input.is_action_just_pressed("menu"):
			open("menu")
		return
	if to is Page:
		var open_one := _stack[-1]
		if Input.is_action_just_pressed("menu") or Input.is_action_just_pressed("ui_cancel") or (InputMap.has_action(open_one) and Input.is_action_just_pressed(open_one)):
			to.back()
			return
		if open_one == "map" and (Input.is_action_just_pressed("guide") or Input.is_action_just_pressed("sprint") or (Keys.pad and Input.is_action_just_pressed("pulse"))):
			to.turn(1)
			return
	if _yes():
		to.accept()


func _yes() -> bool:
	return Input.is_action_just_pressed("use") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept")


func _down(a: String, b: String) -> bool:
	return Input.is_action_pressed(a) or Input.is_action_pressed(b)


func _shortcuts() -> void:
	if hud.has_step() and Keys.hit("help"):
		hud.skip_steps()
		return
	for p: String in ["menu", "map", "help"]:
		if Keys.hit(p):
			open(p)
			return


func _hold(on: bool) -> void:
	if on and not _holding:
		_holding = true
		Keys.hold_pointer(self, true)
	elif not on and _holding and not _letting:
		_let_go()


## Gives the hands back only when the key that ended a talk or a page is up again, so it does nothing else.
func _let_go() -> void:
	_letting = true
	await get_tree().physics_frame
	while HANDS.any(func(a: String) -> bool: return Input.is_action_pressed(a)):
		await get_tree().process_frame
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
		return
	var p := World.current.player
	var calm := p.mode == Player.Mode.WALK and not p.held and not _in_danger(p)
	_still = _still + delta if calm and p.velocity.length() < 0.2 and not verses.busy and not hud.has_step() else 0.0
	if calm and Keys.hit("boon") or _still > 3.0:
		_still = 0.0
		var id := await boons(Game.offer())
		Game.add_boon(id)


func _in_danger(p: Player) -> bool:
	return Shade.all.any(func(s: Shade) -> bool: return s.global_position.distance_to(p.global_position) < 22.0)
