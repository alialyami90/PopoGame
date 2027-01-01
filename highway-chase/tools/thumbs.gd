extends SceneTree
## Photographs every car skin and officer for the small pictures in the menu. Needs a window, and rerun it after changing a skin or an officer:
##   godot --path highway-chase --script res://tools/thumbs.gd
func _initialize():
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://menu/thumbs"))
	for e in Profile.CARS:
		var c := Car.make("police"); if e.id != "standard": c.mat.set_shader_parameter("albedo_tex", load("res://models/skins/%s.png" % e.id))
		for k in 4: c.wheels[k].rotation.y = PI if k % 2 == 0 else 0.0
		await shoot(c, Vector2i(224, 144), Vector3(0, 0.72, 0), Vector3(-21, 7, -21), 6.6, "car_" + e.id)
	var menu: GDScript = load("res://menu/menu.gd")
	for e in Profile.OFFICERS: var o: Node3D = menu.model(e.id); await shoot(o, Vector2i(192, 168), Vector3(0, 1.625 * (1.03 if e.id == "boone" else 0.965 if e.id == "vega" else 1.0), 0), Vector3(-2.4, 0.35, -8), 4.2, "officer_" + e.id)
	quit()
func shoot(n: Node3D, size: Vector2i, aim: Vector3, off: Vector3, fov: float, file: String):
	var v := SubViewport.new(); v.size = size * 2; v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v); v.add_child(n)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("a7a3a6"); env.ambient_light_energy = 0.9
	var cam := Camera3D.new(); cam.environment = env; v.add_child(cam); cam.look_at_from_position(aim + off, aim); cam.fov = fov; cam.make_current()
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 205, 0); sun.light_color = Color("ffdcb0"); sun.light_energy = 1.5; v.add_child(sun)
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw; var im := v.get_texture().get_image(); im.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS); im.save_png("res://menu/thumbs/%s.png" % file); v.queue_free()
