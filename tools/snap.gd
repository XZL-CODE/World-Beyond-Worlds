extends RefCounted
## Takes the picture the player would see. The game draws in linear light and the screen does the last conversion,
## so a plain get_image() is far too dark: this does that conversion too.

static var _curve: PackedByteArray


## Nothing is drawn from now on until a picture is taken. Switching the loop off is not enough: the engine still draws a whole
## frame whenever something new was sent to the graphics card, and here a frame takes seconds.
static func blind(tree: SceneTree) -> void:
	RenderingServer.render_loop_enabled = false
	tree.root.disable_3d = true


## Await it. Draws a few frames first, and leaves drawing switched on or off the way it was.
static func take(tree: SceneTree, frames := 3) -> Image:
	var was := RenderingServer.render_loop_enabled
	var flat := tree.root.disable_3d
	RenderingServer.render_loop_enabled = true
	tree.root.disable_3d = false
	for i in frames:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := tree.root.get_texture().get_image()
	RenderingServer.render_loop_enabled = was
	tree.root.disable_3d = flat
	img.convert(Image.FORMAT_RGBH)
	return _to_screen(img)


## Half floats to 8 bit sRGB through a table of all 65 536 halves.
static func _to_screen(img: Image) -> Image:
	if _curve.is_empty():
		_curve.resize(65536)
		var all := PackedByteArray()
		all.resize(65536 * 2)
		for i in 65536:
			all.encode_u16(i * 2, i)
		for i in 65536:
			var x := clampf(all.decode_half(i * 2), 0.0, 1.0)
			if is_nan(x):
				x = 0.0
			_curve[i] = roundi(255.0 * (x * 12.92 if x < 0.0031308 else 1.055 * pow(x, 1.0 / 2.4) - 0.055))
	var from := img.get_data()
	var to := PackedByteArray()
	to.resize(from.size() / 2)
	for i in to.size():
		to[i] = _curve[from[i * 2] | (from[i * 2 + 1] << 8)]
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, to)
