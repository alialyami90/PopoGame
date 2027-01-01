extends SceneTree
## Makes the app icon: the police car in front of a low sun. Needs a window:
##   godot --path highway-chase --script res://tools/icon.gd
## Android cuts icons to its own shapes, so the car and the background are separate layers and only the middle 264 of 432 is always seen.
const SIZE := 432
func _initialize():
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://icon"))
	var c := Car.make("police"); for k in 4: c.wheels[k].rotation.y = PI if k % 2 == 0 else 0.0
	c.bar[0].emission_energy_multiplier = 3.0; c.bar[1].emission_energy_multiplier = 3.0
	var car := await car_shot(c); var back := await back_shot()
	car.save_png("res://icon/foreground.png"); back.save_png("res://icon/background.png")
	var all := back.duplicate() as Image; all.blend_rect(car, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	all = all.get_region(Rect2i(66, 66, 300, 300)); all.resize(512, 512, Image.INTERPOLATE_LANCZOS); all.save_png("res://icon/icon.png"); quit()

func view(clear: bool) -> SubViewport:
	var v := SubViewport.new(); v.size = Vector2i.ONE * SIZE * 2; v.own_world_3d = true; v.transparent_bg = clear; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v); return v
func take(v: SubViewport) -> Image:
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw; var im := v.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); im.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS); v.queue_free(); return im

func car_shot(c: Node3D) -> Image:
	var v := view(true); v.add_child(c)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("b3a8a8"); env.ambient_light_energy = 1.0
	var cam := Camera3D.new(); cam.environment = env; v.add_child(cam); var aim := Vector3(0.1, 0.78, -0.6); cam.look_at_from_position(aim + Vector3(-6.2, 3.4, -20.5), aim); cam.fov = 14.4; cam.make_current()
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-34, 215, 0); sun.light_color = Color("ffdcb0"); sun.light_energy = 1.7; v.add_child(sun)
	return await take(v)

func back_shot() -> Image:
	var v := view(false); var n := Node2D.new(); v.add_child(n); n.scale = Vector2.ONE * 2
	n.draw.connect(func():
		var road := 248.0; var sky := [Color("5b3a4a"), Color("d0603a"), Color("f9b93c")]
		for y in int(road): var f := y / road * 2.0; n.draw_rect(Rect2(0, y, SIZE, 1.5), sky[0].lerp(sky[1], f) if f < 1 else sky[1].lerp(sky[2], f - 1))
		n.draw_circle(Vector2(216, 186), 104, Color("ffe7a6"), true, -1, true)
		n.draw_rect(Rect2(0, road, SIZE, SIZE - road), Color("2c2527"))
		for k in 3: n.draw_rect(Rect2(0, road + 1 + k * 9, SIZE, 6), [Color("f9b93c"), Color("e58a35"), Color("d0603a")][k]))
	return await take(v)
