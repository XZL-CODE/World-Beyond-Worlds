extends Node
## Writes core/needs.gd, the list of all that the worlds are drawn with, or checks that nothing is missing from it.
##   WBW_NEEDS=seen.txt WBW_PLAY=res://tests/story.tscn godot --headless --path . --fixed-fps 60 res://tools/needs.tscn -- isles 14
## runs another scene and writes down every pairing of a shader and a kind of mesh that comes to be meanwhile, one per line, with the
## world it was seen in. A story test sees everything a player can see. tools/needs.sh runs them all and
##   godot --headless --path . res://tools/needs.tscn -- write seen.txt...
## makes the list of it.

const EVERY := 5.0                       ## seconds of play between two looks at everything: a material may be changed later

var _out: FileAccess
var _seen := {}
var _new: Array[Array] = []              ## [thing, picture in which it came]
var _rest := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var a := OS.get_cmdline_user_args()
	if a.size() and a[0] == "write":
		_write(a.slice(1))
		get_tree().quit()
		return
	_out = FileAccess.open(OS.get_environment("WBW_NEEDS"), FileAccess.WRITE)
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is Node3D:
			_new.append([n, Engine.get_process_frames()]))
	get_tree().root.add_child.call_deferred(load(OS.get_environment("WBW_PLAY")).instantiate())


func _process(delta: float) -> void:
	while _new.size() and Engine.get_process_frames() - _new[0][1] > 1:
		var n: Variant = _new.pop_front()[0]
		if is_instance_valid(n) and n.is_inside_tree():
			_look(n)
	_rest -= delta
	if _rest < 0.0:
		_rest = EVERY
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			_look(n)


## The world a thing stands in.
func _world(n: Node) -> String:
	while n:
		if n is World:
			return n.id
		n = n.get_parent()
	return ""


func _look(n: Node) -> void:
	var w := _world(n)
	if w == "":
		return
	if n is GeometryInstance3D:
		var g: GeometryInstance3D = n
		var mesh: Mesh
		var how := 0
		if g is MeshInstance3D:
			mesh = g.mesh
			how = Kiln.SKIN if g.skin or not g.skeleton.is_empty() and g.get_node_or_null(g.skeleton) is Skeleton3D else 0
		elif g is MultiMeshInstance3D and g.multimesh:
			mesh = g.multimesh.mesh
			how = Kiln.MANY | (Kiln.COLOR if g.multimesh.use_colors else 0) | (Kiln.CUSTOM if g.multimesh.use_custom_data else 0)
		elif g is GPUParticles3D:
			mesh = g.draw_pass_1
			how = Kiln.MANY | Kiln.COLOR | Kiln.CUSTOM
			if g.process_material is ParticleProcessMaterial:
				_note(w, "dust", Kiln.stir(g.process_material), 0, 0)
		elif g is Label3D:
			_note(w, "label", g.billboard, 0, 0)
		if mesh:
			for s in mesh.get_surface_count():
				var m: Material = g.material_override
				if m == null and g is MeshInstance3D:
					m = g.get_active_material(s)
				if m == null:
					m = mesh.surface_get_material(s)
				_pair(w, m, mesh, s, how)
				_pair(w, g.material_overlay, mesh, s, how)
	elif n is Terrain:
		for m: Mesh in n._grids:
			_pair(w, n.material, m, 0, 0)
	elif n is Grass:
		if n._mat:
			for m: Mesh in Grass._meshes:
				_pair(w, n._mat, m, 0, 0)
		if n._flower_mat:
			_pair(w, n._flower_mat, Grass._flower_mesh, 0, 0)
	elif n is Scatter:
		for d: Resource in n._keep:
			if d is PropData:
				_dressed(w, d)
	elif w == "mote" and n is World:            # what stands on its hill is drawn by lot: whatever might
		for p: String in n.props():
			if PropData.exists(p):
				_dressed(w, PropData.of(p))
	elif "_dressed" in n:                       # a crowd
		for m: Mesh in n._dressed.values():
			for s in m.get_surface_count():
				_pair(w, m.surface_get_material(s), m, s, Kiln.MANY)


func _dressed(w: String, d: PropData) -> void:
	for level in d.levels.size():
		var m := Mats.dress(d, level)
		for s in m.get_surface_count():
			_pair(w, m.surface_get_material(s), m, s, 0)


func _pair(w: String, m: Material, mesh: Mesh, s: int, how: int) -> void:
	if m == null:
		return
	var shader := "?" + m.get_class()
	if m is ShaderMaterial and m.shader:
		shader = m.shader.resource_path.trim_prefix("res://shaders/").trim_suffix(".gdshader")
	var d := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
	_note(w, shader, d.format, d.primitive, how)
	_pair(w, m.next_pass, mesh, s, how)


func _note(w: String, shader: String, form: int, kind: int, how: int) -> void:
	var line := "%s %s %d %d %d" % [w, shader, form, kind, how]
	if not _seen.has(line):
		_seen[line] = true
		_out.store_line(line)
		_out.flush()


## All that was seen in any run, sorted; pairs that several worlds share are written once.
func _write(files: PackedStringArray) -> void:
	var of := {}
	var lit := {}
	for f in files:
		for l in FileAccess.get_file_as_string(f).split("\n", false):
			var p := l.split(" ")
			if p[1].begins_with("?"):
				print("not one of our shaders, left out: ", l)       # the kiln cannot make these; there should be none
				continue
			if not p[1] in Kiln.APART and not lit.has(p[1]):
				lit[p[1]] = not RegEx.create_from_string("render_mode[^;]*unshaded").search(FileAccess.get_file_as_string("res://shaders/%s.gdshader" % p[1]))
			var pair := '["%s", %s, %s, %s]' % [p[1], p[2], p[3], p[4]]
			if not of.has(pair):
				of[pair] = {}
			of[pair][p[0]] = true
	var pairs := of.keys()
	pairs.sort()
	var s := "class_name Needs\nextends RefCounted\n"
	s += "## What the worlds are drawn with: every shader together with every kind of mesh it is ever used on. For each pair the graphics chip\n"
	s += "## needs programs of its own; Kiln has them made before a world is shown. tools/needs.sh plays all worlds through and writes this file;\n"
	s += "## run it again after new things have been put into a world. One that is missing here only means a jerk when it first appears.\n\n"
	s += "## [shader, format of the mesh, primitive, how it is drawn (see Kiln)], and the worlds it is seen in. Two are no shaders: \"label\" is letters\n"
	s += "## that stand in the world, with how they turn to who looks at them; \"dust\" is the way particles move, see Kiln.stir.\nconst PAIRS: Array[Array] = [\n"
	for p: String in pairs:
		var ws: Array = of[p].keys()
		ws.sort()
		s += '\t[%s, "%s"],\n' % [p.trim_prefix("[").trim_suffix("]"), " ".join(PackedStringArray(ws))]
	s += "]\n"
	var names := lit.keys().filter(func(n: String) -> bool: return lit[n])
	names.sort()
	s += "## those that are lit: large programs, many times the work of the others\nconst LIT: Array[String] = [%s]\n" % ", ".join(names.map(func(n: String) -> String: return '"%s"' % n))
	FileAccess.open("res://core/needs.gd", FileAccess.WRITE).store_string(s)
	print("%d pairs, %d of %d shaders lit" % [pairs.size(), names.size(), lit.size()])
