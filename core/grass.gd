class_name Grass
extends Node3D
## Grass and flowers around the eye, grown from the land's height and cover maps in the vertex shader.

var land: LandData


func setup(_data: LandData, _look := {}) -> void:
	land = _data


func follow(_eye: Vector3) -> void:
	pass
