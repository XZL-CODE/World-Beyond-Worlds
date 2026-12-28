class_name Player
extends CharacterBody3D
## The traveller: walking, running, jumping, gliding, swimming, the light pulse, and the abilities of each world.
## Origin at the feet. Collides with layers 1 (land) and 2 (props), is on layer 3.

signal jumped
signal landed(speed: float)
signal pulsed(at: Vector3, reach: float, power: int)
signal fainted

enum Mode {WALK, AIR, GLIDE, SWIM, DASH, FLY, RIDE}

var world: World
var mode := Mode.WALK
var figure: Figure
var cam: Cam
var held := false                    ## no control: talks and pictures
var seat: Node3D


func _init() -> void:
	name = "Player"
	collision_layer = 4
	collision_mask = 3
	var c := CollisionShape3D.new()
	var k := CapsuleShape3D.new()
	k.radius = 0.28
	k.height = 1.5
	c.shape = k
	c.position.y = 0.75
	add_child(c)
	figure = Figure.traveller()
	add_child(figure)
	cam = Cam.new()
	cam.player = self
	cam.top_level = true
	add_child(cam)


func _ready() -> void:
	cam.make_current()


func _physics_process(delta: float) -> void:
	if held or mode == Mode.RIDE:
		return
	var m := Keys.move().rotated(cam.yaw)
	var want := Vector3(m.x, 0, -m.y) * (Game.run_speed() if Keys.down("sprint") else Game.walk_speed())
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, delta * 10.0))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, delta * 10.0))
	velocity.y -= 18.0 * delta
	if is_on_floor() and Keys.hit("jump"):
		velocity.y = sqrt(2.0 * 18.0 * Game.jump_height())
	if m.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), minf(1.0, delta * 10.0))
	move_and_slide()
	var w := world.water_at(global_position) if world else -INF
	if global_position.y < w - 0.9:
		global_position.y = w - 0.9
		velocity.y = maxf(velocity.y, 0.0)


## Puts the traveller somewhere, at rest, with the camera behind.
func warp(at: Vector3, yaw := 0.0) -> void:
	global_position = at
	rotation.y = yaw
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	cam.yaw = yaw
	cam.settle()


func hold(on: bool) -> void:
	held = on


## Sits on something that moves until ride(null).
func ride(on: Node3D) -> void:
	seat = on
	mode = Mode.RIDE if on else Mode.AIR


func hurt(_amount: int, _from: Vector3) -> void:
	pass


## A throw: springs, gusts.
func push(v: Vector3) -> void:
	velocity += v


## Called every physics frame by rising air while the traveller is in it.
func lift(_strength: float) -> void:
	pass


func facing() -> Vector3:
	return -global_basis.z
