extends CanvasLayer
## Autoload "Ui". Everything drawn over the world. Play code calls these; none of them needs to know how it looks.

signal opened(page: String)
signal closed(page: String)
signal title_chosen(what: String)    ## "continue" "new"
signal journey_chosen(world: String)  ## a world picked on the nest map
signal lamp_chosen(lamp: String)      ## a lamp picked on the map


## The prompt for what E does now: a text key, or "" for nothing.
func hint(_label: String) -> void:
	pass


## A conversation. who: a Folk (or null for a voice), keys: text keys, one box each. Await it.
func talk(_who: Node3D, _keys: Array[String]) -> void:
	pass


## A question at the end of a talk. Returns the index picked.
func choose(_keys: Array[String]) -> int:
	return 0


## Lines of a poem over the picture, slowly in and out. Await it.
func poem(_keys: Array[String], _seconds := 5.0) -> void:
	pass


## The name of a place in brush letters.
func place(_key: String, _under := "") -> void:
	pass


## A short line at the side: Ui.toast("isles.toast.kite").
func toast(_key: String, _args := {}) -> void:
	pass


## The one goal on screen. at: where, or Vector3.INF. have/most: a count, 0 for none.
func goal(_key: String, _at := Vector3.INF, _have := 0, _most := 0) -> void:
	pass


## Offers three boons and returns the one picked.
func boons(offer: Array[String]) -> String:
	return offer[0]


## Shows a new ability: its name, one line, the key to press. Await it.
func ability(_id: String) -> void:
	pass


## One step card, on screen until step_done(): an action to draw as a key cap and a text key.
func step(_id: String, _action: String, _key: String) -> void:
	pass


func step_done(_id: String) -> void:
	pass


## title menu map help settings. The world stands still behind menu, map, help and settings.
func open(_page: String) -> void:
	pass


func close() -> void:
	pass


## Hide everything for pictures and travel between worlds.
func quiet(_on: bool) -> void:
	pass
