extends Node
## The wind takes pity: where somebody has called it twice and still not got up or over, it stays from the third time on.

const TRIES := 3
const NEAR := 7.0                     ## metres round a place that count as calling there

class Place:
	var from := Vector3.ZERO          ## where one calls
	var high := 20.0                  ## how far up it carries
	var done := Callable()            ## nothing left to do here; without one the place never closes
	var stay := Callable()            ## leaves a wind there in its own way
	var tries := 0

var world: World

var _places: Array[Place] = []
var _wait := 0.0


func add(from: Vector3, high: float, done := Callable(), stay := Callable()) -> void:
	var p := Place.new()
	p.from = from
	p.high = high
	p.done = done
	p.stay = stay
	_places.append(p)


func _physics_process(_delta: float) -> void:
	var p := world.player
	if p == null:
		return
	var called := p._gale_wait > _wait
	_wait = p._gale_wait
	if called:
		_count(p.global_position)


func _count(at: Vector3) -> void:
	for q in _places:
		var d := at - q.from
		if q.tries >= TRIES or absf(d.y) > 5.0 or Vector2(d.x, d.z).length() > NEAR or q.done.is_valid() and q.done.call():
			continue
		q.tries += 1
		if q.tries == TRIES:
			if q.stay.is_valid():
				q.stay.call()
			else:
				world.updraft(q.from + Vector3.DOWN * 0.3, 2.6, q.high, 11.0)
			Ui.toast("inkcloud.toast.wind")
