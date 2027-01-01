extends Node
## Drives the real game with fake key presses and touches, and checks the results.
## Run: godot --headless --fixed-fps 60 res://test/drive.tscn   (add "-- pics" with a display for pictures)
var g; var fails := 0; var pics := false
func key(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e)
func touch(p: Vector2, down: bool, i := 0): var e := InputEventScreenTouch.new(); e.position = p; e.pressed = down; e.index = i; Input.parse_input_event(e); Input.flush_buffered_events()
func drag(p: Vector2, i := 0): var e := InputEventScreenDrag.new(); e.position = p; e.index = i; Input.parse_input_event(e); Input.flush_buffered_events()
func wait(t: float): var t0: float = g.time; while g.time < t0 + t: await get_tree().process_frame
func ok(n: String, c: bool, v = ""): print(("PASS " if c else "FAIL ") + n + "  " + str(v)); fails += 0 if c else 1
func pic(n: String):
	if not pics: return
	RenderingServer.render_loop_enabled = true  # needs --fixed-fps; drawing is off the rest of the time
	for k in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://shot_t_%s.png" % n)
	print("draw calls %d, triangles %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]); RenderingServer.render_loop_enabled = false
func _ready():
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(720, 1280)
	pics = "pics" in OS.get_cmdline_user_args(); if pics: RenderingServer.render_loop_enabled = false
	Settings.path = "user://none.cfg"; Settings.open()   # the default settings, whatever this PC has saved; "-- assisted" tests the other steering
	g = load("res://main.tscn").instantiate(); add_child(g); await pic("start")
	for c in g.traffic: c.s += 5000 # clear road for handling checks
	g.sus.s += 120
	await wait(2); var x0: float = g.me.x; key(KEY_RIGHT, true); await wait(0.5); key(KEY_RIGHT, false); await wait(0.4); ok("right key moves right", g.me.x > x0 + 0.8, g.me.x - x0)
	g.me.x = 0; g.me.yaw = 0; g.phi = 0; x0 = g.me.x; key(KEY_LEFT, true); await wait(0.5); key(KEY_LEFT, false); await wait(0.4); ok("left key moves left", g.me.x < x0 - 0.8, g.me.x - x0)
	var v0: float = g.me.v; key(KEY_DOWN, true); await wait(0.8); ok("brake slows", g.me.v < v0 - 6, g.me.v - v0); key(KEY_DOWN, false); await wait(4)
	g.me.x = 2; g.me.yaw = 0; g.phi = 0   # the free car doesn't come back to the lane by itself
	key(KEY_LEFT, true); await wait(0.25); key(KEY_SPACE, true); var big := 0.0; var t0: float = g.time
	while g.time < t0 + 0.55: await get_tree().process_frame; big = max(big, absf(g.me.yaw - g.phi))
	ok("handbrake slides the tail", big > 0.15, big); await pic("slide"); key(KEY_SPACE, false); key(KEY_LEFT, false); await wait(2); ok("slide recovers", absf(g.me.yaw - g.phi) < 0.05, g.me.yaw - g.phi); g.me.yaw = 0; g.phi = 0
	# one thumb does everything: same finger, one press
	var b: Vector2 = g.hud.size; var c := Vector2(b.x * 0.6, b.y * 0.86); g.me.x = 0
	touch(c, true); drag(c + Vector2(50, 0)); x0 = g.me.x; await wait(0.5); ok("thumb steers right, gently", g.me.x > x0 + 0.3 and g.input_steer > 0.1 and g.input_steer < 0.6 and not g.braking, [g.me.x - x0, g.input_steer]); await pic("thumb_steer")
	drag(c + Vector2(300, 0)); drag(c + Vector2(240, 0)); await wait(0.2); ok("long drag turns back at once", g.input_steer < 0.6, g.input_steer); touch(c, false); await wait(1.5)
	v0 = g.me.v; touch(c, true); drag(c + Vector2(4, 90)); await wait(0.6); ok("thumb pull brakes", g.braking and not g.thumb.slide and g.me.v < v0 - 4, g.me.v - v0); await pic("thumb_brake"); touch(c, false); await wait(0.1); ok("lifting the thumb lets go", not g.braking and not g.thumb.held(), g.thumb.id); await wait(3)
	g.me.x = 0; touch(c, true); drag(c + Vector2(-100, 0)); await wait(0.2); drag(c + Vector2(-100, 95)); big = 0.0; t0 = g.time
	while g.time < t0 + 0.45: await get_tree().process_frame; big = max(big, absf(g.me.yaw - g.phi))
	ok("thumb pull in a turn slides", big > 0.15 and g.thumb.slide and not g.braking, big); await pic("thumb_slide"); drag(c + Vector2(20, 95)); ok("slide holds while countersteering", g.thumb.slide and g.thumb.steer > 0, g.thumb.steer); touch(c, false); await wait(2)
	touch(c, true, 0); touch(c + Vector2(50, -300), true, 1); drag(c + Vector2(250, -300), 1); ok("second finger is ignored", g.thumb.steer == 0.0, g.thumb.steer); touch(c, false, 1); touch(c, false, 0)
	# the buttons: left and right side by side, slide on the other side
	Settings.buttons = true; var pad: Pads = g.thumb.pads; var l := pad.box("left").get_center(); var r := pad.box("right").get_center(); var sl := pad.box("slide").get_center()
	g.sus.s = g.me.s + 150   # out of the way
	g.me.x = 0; g.me.yaw = 0; g.phi = 0; x0 = 0.0; touch(l, true); await wait(0.5); ok("left button steers left", g.me.x < -0.1 and g.input_steer < -0.8, [g.me.x, g.input_steer]); drag(r); await wait(0.4); ok("rolling the thumb over steers right", g.input_steer > 0.5, g.input_steer); touch(r, false)
	touch(l, true, 0); touch(r, true, 1); ok("the newest direction wins", g.thumb.steer > 0); touch(r, false, 1); ok("and lets the first one back in", g.thumb.steer < 0); touch(l, false, 0); ok("letting go centres", not g.thumb.held() and g.thumb.steer == 0.0); await wait(0.5)
	g.me.x = 2; g.me.yaw = 0; g.phi = 0; touch(l, true, 0); await wait(0.25); touch(sl, true, 1); big = 0.0; t0 = g.time
	while g.time < t0 + 0.55: await get_tree().process_frame; big = max(big, absf(g.me.yaw - g.phi))
	ok("slide button with a direction slides", big > 0.15 and not g.braking, big); await pic("buttons"); touch(sl, false, 1); touch(l, false, 0); ok("letting go ends the slide", not g.thumb.slide)
	touch(Vector2(b.x * 0.4, b.y * 0.5), true); ok("the road above the buttons does nothing", not g.thumb.held() and not g.thumb.slide); touch(Vector2(b.x * 0.4, b.y * 0.5), false); Settings.buttons = false; await wait(1)
	touch(g.hud.look_box().get_center(), true); touch(g.hud.look_box().get_center(), false); await get_tree().process_frame; ok("look label is tappable", g.look == 1 and not g.thumb.held(), g.look); g.set_look(0)
	for k in Gfx.LOOKS.size(): key(KEY_L, true); key(KEY_L, false); await get_tree().process_frame
	ok("look key cycles back", g.look == 0, g.look)
	await wait(25); ok("hands off stays on the road", absf(Contact.wall(g.me)) < 0.05, g.me.x)
	g.demo = true; var caught := 0; var was := false; var far := 0.0; var bad := 0; t0 = g.time; var lo := 99.0; var chunks_min := 99; var deep := 0.0; var dug := 0.0; var cars: Array = [g.me, g.sus] + g.traffic.filter(func(c): return c.dir > 0)
	while g.time < t0 + 400:
		await get_tree().process_frame
		if g.busted and not was: caught += 1; print("  caught at %.0f s" % (g.time - t0))
		was = g.busted; far = max(far, g.sus.s - g.me.s); if not g.busted: lo = min(lo, g.sus.s - g.me.s)
		if is_nan(g.me.x) or g.me.position.y < -20 or absf(g.me.x) > 8: bad += 1
		for i in cars.size():
			dug = maxf(dug, absf(Contact.wall(cars[i])))
			for j in range(i + 1, cars.size()): deep = maxf(deep, Contact.touch(cars[i], cars[j]).get("depth", 0.0))
		chunks_min = min(chunks_min, g.road.chunks.size())
	ok("autopilot can catch suspects", caught >= 1, caught); ok("no broken positions over 400 s", bad == 0, bad); ok("cars never sink into each other", deep < 0.25, deep); ok("cars never sink into the barriers", dug < 0.10, dug); ok("suspect never falls behind or vanishes", lo > -60 and far < 420, [lo, far]); ok("road always built ahead", chunks_min >= 9, chunks_min); ok("nodes are cleaned up", get_tree().get_node_count() < 900, get_tree().get_node_count())
	print("distance driven %.1f km" % (g.me.s / 1000)); print("FAILS: %d" % fails); get_tree().quit(fails)
