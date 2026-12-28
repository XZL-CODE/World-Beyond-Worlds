extends Node
## Autoload "Sound". Plays sound/<name>.ogg, or one of sound/<name>_1.ogg, _2 … picked at random.
## A name without a file is silent, so code can call sounds before they are made. The list of names is in docs/MAKING.md.

const VOICES := 24

var _near: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## One sound. at: where in the world, or Vector3.INF for everywhere. Returns nothing: fire and forget.
func play(_name: String, _at := Vector3.INF, _db := 0.0, _pitch := 1.0) -> void:
	pass


## Fades to a piece of music (sound/music/<name>.ogg), "" for silence.
func music(_name: String, _seconds := 3.0) -> void:
	pass


## Endless background sounds and their loudness 0..1: Sound.ambience({waves = 0.8, wind = 0.3}). Fades from what was.
func ambience(_mix: Dictionary, _seconds := 2.0) -> void:
	pass


## A loop bound to something in the world, or to the traveller when node is null: name, 0..1. 0 stops it.
func loop(_name: String, _amount: float, _node: Node3D = null) -> void:
	pass


## A note of the world's scale, 0 = its lowest: for glimmers that climb a tune, chimes, bells.
func note(_name: String, _degree: int, _at := Vector3.INF, _db := 0.0) -> void:
	pass


## Music and effects, 0..1.
func volume(_music: float, _effects: float) -> void:
	pass
