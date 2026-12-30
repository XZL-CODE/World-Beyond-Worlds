extends Node
## Paints the pictures that hang on the title page until the living one is ready: art/title/<world>.webp. They have to be seen from where
## the title looks (core/ui/pages/title.gd), and are wider than any screen, so that only the sides are cut.
##   RES=2880x1240 tools/dev.sh run --fixed-fps 60 tools/bake/title.tscn -- isles
## On a machine without a graphics chip this takes some minutes.

const Title := preload("res://core/ui/pages/title.gd")


func _ready() -> void:
	OS.set_environment("WBW_STAY", "1")
	var id := OS.get_cmdline_user_args()[0]
	var main: Main = load("res://core/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	for i in 3:
		await get_tree().process_frame
	Game.as_if(id)
	Save.prefs.quality = "high"
	await main.quality.fit()
	get_tree().root.disable_3d = true
	await main.open(id, false)
	Ui.hud.visible = false
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.fov = Title.FOV
	cam.cull_mask &= ~World.GUIDE
	main.world.add_child(cam)
	cam.global_transform = Title.view(main.world, 0.0)
	cam.make_current()
	# the clouds are painted a strip at a time, and grass and far things come when they are looked for
	for i in 240:
		await get_tree().process_frame
	main.world.sky.fill()
	get_tree().root.scaling_3d_scale = 1.0
	get_tree().root.disable_3d = false
	for i in 14:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	print("%s %s: %s" % [id, img.get_size(), error_string(img.save_webp("res://art/title/%s.webp" % id, true, 0.86))])
	get_tree().quit()
