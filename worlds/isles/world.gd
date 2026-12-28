extends World
## World 1, the Drifting Isles: a sea inside a glass float.

const TREES: Array[String] = ["pine_0", "pine_1", "pine_2", "pine_3", "pine_4"]
const BUSHES: Array[String] = ["bush_0", "bush_1", "bush_2"]
const CRAGS: Array[String] = ["crag_0", "crag_1", "crag_2", "crag_3", "crag_4", "crag_5"]
const BOULDERS: Array[String] = ["boulder_0", "boulder_1", "boulder_2", "boulder_3", "boulder_4", "boulder_5"]


func props() -> Array[String]:
	return TREES + BUSHES + CRAGS + BOULDERS + (["maple"] as Array[String])


func stages() -> Array[String]:
	return ["dawn", "morning", "day", "golden", "sunset"]


## The jetty looks north to the peak, so the sun stands behind the traveller's shoulder until noon and goes down in the west.
func hour(h: String) -> Dictionary:
	match h:
		"dawn": return Hours.make("dawn", {sun = Vector2(66, 10)})
		"morning": return Hours.make("morning", {sun = Vector2(52, 30)})
		"day": return Hours.make("day", {sun = Vector2(24, 50)})
		"golden": return Hours.make("golden", {sun = Vector2(306, 24)})
		"sunset": return Hours.make("sunset", {sun = Vector2(286, 5)})
		"blue": return Hours.make("blue", {sun = Vector2(276, -7)})
		"night": return Hours.make("night", {sun = Vector2(38, 36)})
	return Hours.make(h)


func arrival() -> Transform3D:
	return Transform3D(Basis(), place("jetty"))


func lay() -> void:
	scatter.add(land, "pine", TREES, 1300.0, 0.2)
	await breathe()
	scatter.add(land, "bush", BUSHES, 260.0)
	await breathe()
	scatter.add(land, "cliff", CRAGS, 1300.0, 0.0)
	await breathe()
	scatter.add(land, "boulder", BOULDERS, 420.0, 0.0)
	await breathe()
	put("maple", place("maple"), 0.6, 1.0, false)
