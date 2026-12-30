class_name Bounce
extends Node3D
## Something soft that throws you up: a drum, a mushroom, a cloud pad.

signal threw


var radius := 1.2
var height := 6.0                    ## how high it throws
var prop := ""                       ## model to show; empty for one the world has placed itself
var squash: Node3D                   ## what gives way under the feet; a world may hand in its own thing

var _top := 0.0
var _press := 0.0
var _speed := 0.0
var _rest := 0.0
var _size := Vector3.ONE


func _init(r := 1.2, h := 6.0, model := "") -> void:
	radius = r
	height = h
	prop = model


func _ready() -> void:
	if prop != "" and PropData.exists(prop):
		var p := Prop.make(prop, false)
		add_child(p)
		squash = p
		_top = p.data.bounds.end.y
		_stand()
	if squash:
		_size = squash.scale


## Something to stand on that does not shrink with the picture.
func _stand() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius * 0.92
	s.height = maxf(_top, 0.1)
	c.shape = s
	c.position.y = _top - s.height * 0.5
	b.add_child(c)
	add_child(b)


func _physics_process(delta: float) -> void:
	_rest -= delta
	var p := World.current.player if World.current else null
	if p and _rest < 0.0 and not p.held and p.mode != Player.Mode.RIDE:
		var d := p.global_position - global_position
		if Vector2(d.x, d.z).length() < radius and absf(d.y - _top) < 0.3 and p.velocity.y < 0.6:
			_throw(p)
	if squash and (absf(_press) > 0.001 or absf(_speed) > 0.01):
		_speed += (-_press * 210.0 - _speed * 9.0) * delta
		_press += _speed * delta
		squash.scale = _size * Vector3(1.0 + _press * 0.35, 1.0 - _press, 1.0 + _press * 0.35)


func _throw(p: Player) -> void:
	_rest = 0.35
	_speed = 6.5
	p.push(Vector3.UP * (sqrt(2.0 * Player.RISE * height) + 0.2 - p.velocity.y))
	var at := global_position + Vector3.UP * _top
	Sound.play("bounce", at)
	Fx.ring(at, radius * 1.7)
	Fx.burst("dust", at)
	threw.emit()
