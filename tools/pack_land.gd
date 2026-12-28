extends SceneTree
## Packs build/land/<name>/ into worlds/<name>/land.res.
##   godot --headless --path . -s tools/pack_land.gd -- isles [celadon ...]


func _initialize() -> void:
	for name in OS.get_cmdline_user_args():
		pack(name)
	quit()


func pack(name: String) -> void:
	var from := "res://build/land/%s/" % name
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + "info.json"))
	var d := LandData.new()
	d.span = info.span
	d.size = int(info.size)
	d.low = info.low
	d.high = info.high
	d.height = Image.create_from_data(d.size, d.size, false, Image.FORMAT_R16, FileAccess.get_file_as_bytes(from + "height.u16"))
	var m := int(info.mask)
	d.mask = Image.create_from_data(m, m, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(from + "mask.rgba8"))
	var floats := FileAccess.get_file_as_bytes(from + "lists.f32").to_float32_array()
	for k in info.lists:
		var at: Array = info.lists[k]
		d.lists[k] = floats.slice(int(at[0]), int(at[0]) + int(at[1]) * 8)
	for k in info.places:
		var p: Dictionary = info.places[k].duplicate()
		p.p = Vector3(p.p[0], p.p[1], p.p[2])
		d.places[k] = p
	for k in info.lines:
		var pts := PackedVector3Array()
		var wide := PackedFloat32Array()
		for q in info.lines[k]:
			pts.append(Vector3(q[0], q[1], q[2]))
			if q.size() > 3:
				wide.append(q[3])
		d.lines[k] = pts
		if wide.size() > 0:
			d.lines[k + ".width"] = wide
	DirAccess.make_dir_recursive_absolute("res://worlds/%s" % name)
	var to := "res://worlds/%s/land.res" % name
	var err := ResourceSaver.save(d, to, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s, %d KB" % [to, error_string(err), FileAccess.get_file_as_bytes(to).size() / 1024])
