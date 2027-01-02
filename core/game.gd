extends Node
## Autoload "Game". The traveller's journey: Light and levels, boons, abilities, flame, and a book of what has been done in
## each world. Holds numbers only; the world, the player and the screen listen to its signals.

signal light_changed(gained: int, at: Vector3)     ## at is Vector3.INF when it has no place
signal levelled(level: int)                        ## the screen offers three boons
signal boon_added(id: String)
signal flame_changed(now: int, most: int)
signal ability_gained(id: String)
signal noted(kind: String, id: String)             ## something was done for the first time
signal bag_changed

const WORLDS: Array[String] = ["isles", "celadon", "sandfall", "clockmoon", "inkcloud", "candlestar"]
const BOONS: Array[String] = ["stride", "wing", "leap", "flame", "heart", "draw"]
const ABILITIES: Array[String] = ["glide", "leap2", "dash", "melt", "gale", "fly"]     ## the one each world gives. "leap2" is the second leap in the air, the third in all
const LIGHT := {glimmer = 5, shade = 10, home = 10, lamp = 15, vista = 30, peak = 30, folk = 60, mote = 80, beacon = 100}
const DAY_LENGTH := 0.0

var world := "isles"
var cycle := 1                       ## which time round the ring
var level := 1
var light := 0                       ## towards the next level
var boons: Dictionary = {}           ## id -> how many times taken
var abilities: Dictionary = {}       ## id -> true
var flame := 5
var waiting := 0                     ## levels whose boon has not been chosen yet
var bag: Dictionary = {}             ## things carried for people: id -> count
var books: Dictionary = {}           ## world -> kind -> id -> true
var lamp := ""                       ## the last lamp rested at in this world
var rests: Dictionary = {}           ## world -> the last lamp rested at there, while the traveller is in another one
var homing := false                  ## the ring has closed, and its last morning has not been seen to the end
var depth := 0                       ## deepest mote world finished
var mote: Dictionary = {}            ## while inside a keepsake: {seed, kind, depth, keep, home, lamp, at}, see enter_mote
var seconds := 0.0
var steps: Dictionary = {}           ## onboarding cards already done
var lights: Dictionary = {}          ## world -> [[x, y, z], ...]: what burns there, to be seen from the world above
var marks: Dictionary = {}           ## world -> [[x, y, z], ...]: the traveller's own marks on its map, in the order they were made
var trace: Array = []                ## how the traveller walked in the very first minute, see core/trace.gd


func _process(delta: float) -> void:
	seconds += delta


func fresh() -> void:
	world = "isles"
	cycle = 1
	level = 1
	light = 0
	boons = {}
	abilities = {}
	flame = 5
	waiting = 0
	bag = {}
	books = {}
	lamp = ""
	rests = {}
	homing = false
	depth = 0
	mote = {}
	seconds = 0.0
	steps = {}
	lights = {}
	marks = {}
	trace = []


## For tests and pictures: a new journey as it is when somebody arrives in this world, with what the worlds before it gave.
func as_if(w: String) -> void:
	fresh()
	var n := WORLDS.find(w)
	for i in n:
		world = WORLDS[i]
		abilities[ABILITIES[i]] = true
		for b: String in ["one", "two", "three"]:
			book("beacon")[b] = true
		book("warden")["rode"] = true
	world = w
	if n > 0:
		steps.all = true
	level = 1 + 6 * n
	for i in level - 1:
		boons[BOONS[i % BOONS.size()]] = boon(BOONS[i % BOONS.size()]) + 1
	flame = most_flame()


## The ring has closed: the first morning again. What one has become stays; what there was to do is there again, a little stronger.
func next_round() -> void:
	cycle += 1
	world = "isles"
	books = {isles = {story = {lantern = true}}}
	bag = {oil = 1} if bag.has("oil") else {}      # borrowed, and on its way home
	lights = {}
	marks = {}
	lamp = ""
	rests = {}
	homing = true
	steps.all = true
	flame = most_flame()


## To another world, and there to the lamp rested at last.
func go(w: String) -> void:
	rests[world] = lamp
	world = w
	lamp = rests.get(w, "")


## ---- Light and levels

func need(l := level) -> int:
	return int(40 + 25 * pow(l, 1.35))


## How many worlds lie below this one, counted through all rounds: 0 in World 1, 6 when it comes round again.
func plane() -> int:
	return maxi(0, WORLDS.find(world if mote.is_empty() else mote.home)) + WORLDS.size() * (cycle - 1)


## What Light is worth here. The higher the world, the brighter: so levels come at the same pace for ever, though each asks for more.
func worth() -> float:
	var k := plane()
	return snappedf(1.0 + 0.9 * k + 0.12 * k * k, 0.2)


func gain(amount: int, at := Vector3.INF) -> void:
	amount = roundi(amount * worth())
	light += amount
	light_changed.emit(amount, at)
	while light >= need():
		light -= need()
		level += 1
		waiting += 1
		levelled.emit(level)


func add_boon(id: String) -> void:
	boons[id] = boon(id) + 1
	waiting = maxi(0, waiting - 1)
	if id == "flame":
		heal(99)
	boon_added.emit(id)


func boon(id: String) -> int:
	return int(boons.get(id, 0))


## Three different boons to choose from.
func offer() -> Array[String]:
	var a := BOONS.duplicate()
	a.shuffle()
	return a.slice(0, 3)


func can(ability: String) -> bool:
	return abilities.has(ability)


## Golden threads in the traveller's scarf: one for every gift, and one for every time round.
func threads() -> int:
	return abilities.size() + cycle - 1


func learn(ability: String) -> void:
	if not can(ability):
		abilities[ability] = true
		ability_gained.emit(ability)


## ---- what the boons come to

## The first six of a kind count in full, which is what one time round gives; the ones after them count less and less, but never nothing.
func _worth_of(id: String) -> float:
	var n := boon(id)
	return float(n) if n <= 6 else 6.0 + 4.0 * log(1.0 + (n - 6) / 4.0)


func walk_speed() -> float: return 4.2 * (1.0 + 0.05 * _worth_of("stride"))
func run_speed() -> float: return 7.5 * (1.0 + 0.07 * _worth_of("stride"))
func jump_height() -> float: return 1.4 + 0.22 * _worth_of("leap")
func leaps() -> int: return 2 if can("leap2") else 1                      ## in the air, after the jump itself
func grip() -> float: return 22.0 + 1.5 * (level - 1)                    ## metres one can climb without a rest
func sink_speed() -> float: return 2.1 / (1.0 + 0.16 * _worth_of("wing"))
func glide_speed() -> float: return 10.0 + 0.7 * _worth_of("wing")
func fly_speed() -> float: return 1.4 * glide_speed()
func pulse_reach() -> float: return 6.0 + 0.8 * _worth_of("heart")
func pulse_power() -> int: return 1 + int(_worth_of("heart") / 2.0)
func draw_reach() -> float: return 3.0 + 1.6 * _worth_of("draw")
func most_flame() -> int: return 5 + boon("flame")


## ---- flame

func hurt(n := 1) -> void:
	flame = maxi(0, flame - n)
	flame_changed.emit(flame, most_flame())


func heal(n := 1) -> void:
	flame = mini(most_flame(), flame + n)
	flame_changed.emit(flame, most_flame())


## ---- the book. Kinds: glimmer lamp vista peak folk beacon keep warden, or anything a world needs.

func book(kind: String, w := world) -> Dictionary:
	var b: Dictionary = books.get_or_add(w, {})
	return b.get_or_add(kind, {})


func has(kind: String, id: String, w := world) -> bool:
	return books.has(w) and books[w].has(kind) and books[w][kind].has(id)


func count(kind: String, w := world) -> int:
	return books[w][kind].size() if books.has(w) and books[w].has(kind) else 0


## Writes it down. The first time it also gives the kind's Light, and returns true.
func note(kind: String, id: String, at := Vector3.INF, amount := -1) -> bool:
	var b := book(kind)
	if b.has(id):
		return false
	b[id] = true
	var n: int = amount if amount >= 0 else LIGHT.get(kind, 0)
	if n > 0:
		gain(n, at)
	noted.emit(kind, id)
	return true


func finished(w := world) -> bool:
	return has("warden", "rode", w)


## Whether the traveller has been in this world, and so may go there by the map. Whoever was carried out of the world below it has, even
## if they turned round at once and nothing was written down yet.
func known(w: String) -> bool:
	var i := WORLDS.find(w)
	return cycle > 1 or w == world or books.has(w) or i > 0 and finished(WORLDS[i - 1])


func take(item: String, n := 1) -> void:
	bag[item] = int(bag.get(item, 0)) + n
	bag_changed.emit()


func give(item: String, n := 1) -> bool:
	if int(bag.get(item, 0)) < n:
		return false
	bag[item] -= n
	if bag[item] <= 0:
		bag.erase(item)
	bag_changed.emit()
	return true


## Something burns here now: a lamp or a beacon.
func burns(at: Vector3) -> void:
	var l: Array = lights.get_or_add(world, [])
	var p := [roundf(at.x), roundf(at.y), roundf(at.z)]
	if not l.has(p):
		l.append(p)


## ---- mote worlds, the small worlds inside keepsakes. While one is open, world is "mote" and its book is a blank one.

## Into the keepsake `keep` of this world, a `kind` (the name of its prop), standing at `at` [x, y, z, yaw].
func enter_mote(keep: String, kind: String, at: Array) -> void:
	mote = {seed = hash("%s %s %d" % [world, keep, cycle]), kind = kind, depth = 1, keep = keep, home = world, lamp = lamp, at = at}
	_open_mote()


## Text key of the name of where the traveller is.
func here() -> String:
	return "story." + world if mote.is_empty() else "mote.here"


## From one mote into the keepsake inside it, a `kind`.
func deeper(kind: String) -> void:
	mote.depth += 1
	mote.seed = hash([mote.seed, mote.depth])
	mote.kind = kind
	_open_mote()


func _open_mote() -> void:
	world = "mote"
	lamp = ""
	books.erase("mote")


## The task of this mote is done: Light by its depth, once for each depth of a keepsake.
func finish_mote(at := Vector3.INF) -> void:
	depth = maxi(depth, mote.depth)
	var b := book("keep", mote.home)
	var id: String = mote.keep if mote.depth == 1 else "%s~%d" % [mote.keep, mote.depth]
	if not b.has(id):
		b[id] = true
		gain(LIGHT.mote * int(mote.depth), at)
		noted.emit("keep", id)


## Back to the world the keepsake stands in. Returns where one stood.
func leave_mote() -> Array:
	var at: Array = mote.at
	world = mote.home
	lamp = mote.lamp
	mote = {}
	books.erase("mote")
	return at


## ---- the journey on disk

const KEPT: Array[String] = ["world", "cycle", "level", "light", "boons", "abilities", "flame", "waiting", "bag", "books", "lamp", "rests", "homing", "depth", "seconds", "steps", "lights", "marks", "trace"]


func store() -> void:
	var d := {}
	for k in KEPT:
		d[k] = get(k)
	if not mote.is_empty():
		d.world = mote.home
		d.lamp = mote.lamp
		d.books = books.duplicate()
		d.books.erase("mote")
	Save.write_journey(d)


func recall() -> bool:
	var d := Save.read_journey()
	if d.is_empty():
		return false
	fresh()
	for k in KEPT:
		if d.has(k):
			set(k, int(d[k]) if get(k) is int else d[k])
	if not d.has("marks"):
		# written before 1.5, when three fires were enough: what has woken since does not go back to sleep
		for w: String in WORLDS:
			if count("beacon", w) >= 3 and not finished(w):
				book("story", w).free = 1
	return true
