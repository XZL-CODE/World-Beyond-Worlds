class_name Fx
extends RefCounted
## Short effects, fired and forgotten: Fx.burst("sparks", at). Unknown kinds do nothing.
## Kinds: sparks light dust splash ripple petals leaves snow ink mist sand feathers stars


static func burst(_kind: String, _at: Vector3, _opts := {}) -> void:
	pass


## A ring that opens over the ground.
static func ring(_at: Vector3, _radius: float, _color := Color(1.0, 0.72, 0.36), _seconds := 0.6) -> void:
	pass
