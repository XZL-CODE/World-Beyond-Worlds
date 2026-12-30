extends Node
## The kiln, without a screen. The engine makes the graphics chip's programs in jobs of low priority, and while one of them is under way it
## stands still for every shader that is new. Here jobs that only take their time stand in for the programs: nothing may be translated while
## one of them is in work, and the window may never wait for them.
##   timeout 300 godot --headless --path . res://tests/kiln.tscn -- new programs celadon       0 when all is well. A journey has got as far as
##        Celadon, but New is chosen while that world is being got ready, at the step translating, programs, building or faster, or while
##        the size of its picture is being found: size
##   ... -- travel          from a world that is there into the next: the line that fills begins anew
##   ... -- ahead           a small world is entered while others are being got ready
##   ... -- long            one program takes twenty seconds

const LIT := 0.4                      ## seconds that a program of a lit shader takes,
const PLAIN := 0.05                   ## and of any other
const PAUSE := 1500                   ## milliseconds between two pictures; longer, and the window looks dead
const LEAP := 0.12                    ## by so much at once the line that fills may move without anything having been made

var _main: Slow
var _kiln: Awake
var _last := 0
var _longest := 0
var _far := 1.0                       ## how far the line was at the last picture
var _shares: Array[float] = [1.0, 1.0]     ## and the kiln at the last two: the line follows one behind
var _worlds: Array[String] = []       ## all that have come to be
var _wrong := 0
var _heart := Thread.new()            ## beats a hundred times a second. If it stops, too, the whole machine stood still, not the window alone
var _beats: Array[int] = [0, 0]       ## when it beat last, and the longest pause since somebody looked


## The same journey, but it takes a while to find out how large the picture can be, as it does with a screen.
class Slow extends Main:
	func settled(_longest := 12.0) -> void:
		var mine := _look
		var began := Time.get_ticks_msec()
		while mine == _look and Time.get_ticks_msec() - began < 2000:
			await get_tree().process_frame


## The same kiln, at work although there is no screen.
class Awake extends Kiln:
	static var working := 0
	static var lock := Mutex.new()
	var early := ""                     ## the first shader that was translated while a program was in work

	static func cold() -> bool:
		return false

	func give(seconds: float) -> void:
		lock.lock()
		working += 1
		lock.unlock()
		WorkerThreadPool.add_task(func() -> void:
			OS.delay_msec(int(seconds * 1000.0))
			lock.lock()
			working -= 1
			lock.unlock())

	func _grain(p: Array) -> void:
		super(p)
		for i in 3:
			give(LIT if p[0] in Needs.LIT else PLAIN)

	func _fetch(n: String) -> void:
		if working and early.is_empty() and not n in APART:
			early = n
		super(n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _beat() -> void:
	while _beats[0] >= 0:
		var now := Time.get_ticks_msec()
		Awake.lock.lock()
		if _beats[0] > 0:
			_beats[1] = maxi(_beats[1], now - _beats[0])
		if _beats[0] >= 0:
			_beats[0] = now
		Awake.lock.unlock()
		OS.delay_msec(10)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	Awake.lock.lock()
	var skipped := _beats[1]
	_beats[1] = 0
	Awake.lock.unlock()
	if _main and _kiln:
		var far := _main.progress
		if _far < 1.0 and far < _far - 0.001:
			_say_wrong("the line went back from %d %% to %d %%" % [int(_far * 100.0), int(far * 100.0)])
		elif far < 1.0 and far - _far > maxf(_kiln.share - _shares[0], 0.0) + LEAP and _kiln._want.size() > 0:
			_say_wrong("the line jumped from %d %% to %d %%, while %s" % [int(_far * 100.0), int(far * 100.0), _kiln.doing if _kiln.doing else "nothing was made"])
		_far = far
		_shares = [_shares[1], _kiln.share]
	if _last and _kiln:
		if now - _last > PAUSE and skipped > (now - _last) / 3:
			print("(the whole machine stood still for %.1f s)" % (skipped / 1000.0))
			_last = now
			return
		if now - _last > PAUSE:
			_say_wrong("no picture for %.1f s, while %s, %d programs in work" % [(now - _last) / 1000.0, _kiln.doing if _kiln.doing else "nothing was made", Awake.working])
		_longest = maxi(_longest, now - _last)
	_last = now


func _say_wrong(what: String) -> void:
	print("WRONG " + what)
	_wrong += 1


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	_heart.start(_beat)
	Keys.bot = true
	Game.as_if(a[2] if a.size() > 2 else "isles")
	Game.store()
	OS.set_environment("WBW_STAY", "1")
	_main = Slow.new()
	get_tree().root.add_child(_main)
	OS.unset_environment("WBW_STAY")
	_main.kiln.queue_free()
	_kiln = Awake.new()
	_main.kiln = _kiln
	_main.add_child(_kiln)
	_main.child_entered_tree.connect(func(n: Node) -> void:
		if n is World:
			_worlds.append((n as World).id))
	match a[0] if a.size() else "new":
		"new": await _new(a[1] if a.size() > 1 else "programs")
		"travel": await _travel()
		"ahead": await _ahead()
		"long": await _long()
	if _kiln.early:
		_say_wrong("%s was translated while programs were in work" % _kiln.early)
	print("%s: longest pause %.2f s, worlds %s" % ["All in order" if _wrong == 0 else "%d WRONG" % _wrong, _longest / 1000.0, _worlds])
	Awake.lock.lock()
	_beats[0] = -1
	Awake.lock.unlock()
	_heart.wait_to_finish()
	for i in 8:
		_kiln.give(0.25)
	Main.leave(get_tree(), 1 if _wrong else 0)


func _new(step: String) -> void:
	var from := Game.world
	_main.title()
	while true:
		await get_tree().process_frame
		var now := _kiln.doing.begins_with(step) and _kiln.share > 0.02 and (step != "programs" or Awake.working > 4)
		if step == "building":
			now = _main.world != null and not _main.world.is_raised
		elif step == "size":
			now = _main.world != null and not _main.travelling
		if now:
			break
	print("New is chosen in %s, at %d %%, %d programs in work" % [from, int(_kiln.share * 100.0), Awake.working])
	Ui.title_chosen.emit("new")
	if step == "size" and from != Game.WORLDS[0]:
		_far = _main.progress             # that one was all but there, and now another one is wanted: here the line begins anew
	while Game.world != Game.WORLDS[0] or _main.travelling or _main.player == null:
		await get_tree().process_frame
	if step in ["translating", "programs"] and _worlds.count(from) > int(from == Game.WORLDS[0]):
		_say_wrong("%s was built although nobody wanted it any more" % from)
	if _kiln.dropped or _kiln.share < 1.0 or _kiln._asking:
		_say_wrong("the kiln is not done: %.2f" % _kiln.share)


func _travel() -> void:
	await _main.open("isles")
	await _main.uncover(0.1)
	_main.travel("celadon")
	while _main.world == null or _main.world.id != "celadon" or _main.travelling:
		await get_tree().process_frame


func _ahead() -> void:
	await _main.open("isles")
	await _main.uncover(0.1)
	_main._here = 60.0
	while Awake.working == 0 or _kiln._loads.is_empty() or _kiln._loads[-1] < 2.0:
		_main._calm = 5.0
		await get_tree().process_frame
	print("something lit is being got ready ahead, %d programs in work; a small world is entered" % Awake.working)
	var k: Keepsake = _main.world.find_children("*", "Keepsake", true, false)[0]
	_main.enter_mote(k)
	while _main.travelling:
		await get_tree().process_frame


func _long() -> void:
	_kiln.give(20.0)
	await get_tree().create_timer(0.3).timeout
	var began := Time.get_ticks_msec()
	await _kiln._through()
	if Awake.working:
		_say_wrong("after %.1f s all passes for done, but a program is still in work" % ((Time.get_ticks_msec() - began) / 1000.0))
