extends Node
## Reads out of a picture how the engine weighs what a surface mirrors of the sky, and saves it as art/sheen.res for shaders/lib/light.gdshaderinc.
## x across: how flat one looks at the surface; y down: how rough it is. Needed again only when a new engine reckons differently.
##   tools/dev.sh run tools/bake/sheen.tscn
const N := 64

func _ready() -> void:
	RenderingServer.screen_space_roughness_limiter_set_active(false, 0.0, 0.0)
	var view := SubViewport.new()
	view.size = Vector2i(N, N)
	view.own_world_3d = true
	view.use_hdr_2d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 2.0
	eye.position.z = 2.0
	view.add_child(eye)
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = Color.BLACK
	around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.environment.ambient_light_color = Color.BLACK
	around.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	view.add_child(around)
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	card.mesh.size = Vector2(2.0, 2.0)
	view.add_child(card)
	var seen: Array[Image] = []
	for grey: String in ["0.0", "0.5"]:          # metal of this colour: black shows the first number by itself, grey leads to the second
		var s := Shader.new()
		s.code = """shader_type spatial;
void fragment() {
	vec3 t = normalize(cross(VIEW, vec3(0.0, 1.0, 0.0)));
	NORMAL = normalize(VIEW * UV.x + t * sqrt(1.0 - UV.x * UV.x));
	ALBEDO = vec3(%s); METALLIC = 1.0; ROUGHNESS = UV.y; AO = 1.0;
	IRRADIANCE = vec4(100.0, 100.0, 100.0, 1.0);
	RADIANCE = vec4(1.0);
}""" % grey
		var m := ShaderMaterial.new()
		m.shader = s
		card.material_override = m
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		seen.append(view.get_texture().get_image())
	var out := Image.create_empty(N, N, false, Image.FORMAT_RGH)
	for y in N:
		for x in N:
			var a := seen[0].get_pixel(x, y).r
			var b := a + 1.0 - 4.0 * seen[1].get_pixel(x, y).r        # seen = (1 + (1 / k - 1) / 2) * (a + k) / 2, solved for k
			out.set_pixel(x, y, Color(a, (sqrt(maxf(b * b - 4.0 * a, 0.0)) - b) * 0.5, 0.0))
	print("sheen: ", out.get_pixel(32, 32), " ", out.get_pixel(4, 20), " saved: ", error_string(ResourceSaver.save(ImageTexture.create_from_image(out), "res://art/sheen.res")))
	get_tree().quit()
