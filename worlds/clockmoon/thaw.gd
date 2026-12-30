extends Node3D
## Something frozen: a block of clear ice that gives way to a great pulse close by. A small one only makes it crackle.
##   var t := Thaw.new();  add_child(t);  t.freeze_in("chime_ice", 1.2, already);  t.melted.connect(...)

signal melted
signal tapped                        ## light touched it, but too little

const GREAT := 1.4                   ## a pulse this much wider than a tap is a great one

var gone := false
var wide := 1.4                      ## metres from its middle that still count as the ice

var _ice: Prop
var _shape: Array = []
var _size := 1.0
var _k := 1.0                        ## how much of it stands: 1 whole, 0 water
var _turn: Tween                     ## on its way from one to the other


func freeze_in(model: String, size: float, already: bool, solid := true) -> void:
	_size = size
	wide = 1.2 * size
	_ice = Prop.make(model, solid) if PropData.exists(model) else Prop.stand_in(model)
	add_child(_ice)
	_set_k(0.0 if already else 1.0)
	gone = already
	_solid(not already)


## Light at this place, so wide. Returns true when the ice felt it.
func touch(at: Vector3, reach: float) -> bool:
	if gone or not is_visible_in_tree() or at.distance_to(global_position + Vector3.UP * 0.8) > reach + wide * 0.5:
		return false
	if reach < Game.pulse_reach() * GREAT:
		Sound.play("ice_crack", global_position, -12.0, 1.5)
		Fx.burst("snow", global_position + Vector3.UP * _size, {amount = 0.3, size = 0.6})
		tapped.emit()
	else:
		melt()
	return true


func melt() -> void:
	if gone:
		return
	gone = true
	Sound.play("ice_crack", global_position)
	Fx.burst("mist", global_position + Vector3.UP * 0.5, {amount = 0.8})
	Fx.burst("splash", global_position + Vector3.UP * 0.7 * _size, {amount = 0.7})
	_solid(false)
	melted.emit()
	_change().tween_method(_set_k, _k, 0.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The cold comes back, gently.
func freeze(seconds := 2.2) -> void:
	if not gone:
		return
	gone = false
	Sound.play("ice_crack", global_position, -8.0, 0.7)
	Fx.burst("snow", global_position + Vector3.UP, {amount = 0.6})
	_change().tween_method(_set_k, _k, 1.0, seconds).set_trans(Tween.TRANS_SINE)
	await _turn.finished
	while not gone and _holds_somebody():
		await World.frame(true)
		if not is_inside_tree():
			return
	_solid(not gone)


## The ice closes round nobody: it is only cold air until they have stepped out of it.
func _holds_somebody() -> bool:
	return World.current.player and World.current.player.global_position.distance_to(global_position) < wide + 0.4


func _change() -> Tween:
	if _turn:
		_turn.kill()
	_turn = create_tween()
	return _turn


func _set_k(k: float) -> void:
	_k = k
	_ice.visible = k > 0.02
	var s := lerpf(0.72, 1.0, sqrt(maxf(k, 0.0)))
	_ice.scale = Vector3(s, maxf(k, 0.02), s) * _size


func _solid(on: bool) -> void:
	if _ice.body:
		_ice.body.collision_layer = 2 if on else 0
