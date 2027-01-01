extends Node
## Drives the real game with fake key presses and touches, and checks the results.
## Run: godot --headless --fixed-fps 60 res://test/drive.tscn   (add "-- pics" with a display for pictures)
var g; var fails := 0; var pics := false
func key(k: int, down: bool): var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e)
func touch(p: Vector2, down: bool, i := 0): var e := InputEventScreenTouch.new(); e.position = p; e.pressed = down; e.index = i; Input.parse_input_event(e)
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
	g = load("res://main.tscn").instantiate(); add_child(g); await pic("start")
	for c in g.traffic: c.s += 5000 # clear road for handling checks
	g.sus.s += 120
	await wait(2); var x0: float = g.me.x; key(KEY_RIGHT, true); await wait(0.5); key(KEY_RIGHT, false); await wait(0.4); ok("right key moves right", g.me.x > x0 + 0.8, g.me.x - x0)
	x0 = g.me.x; key(KEY_LEFT, true); await wait(0.5); key(KEY_LEFT, false); await wait(0.4); ok("left key moves left", g.me.x < x0 - 0.8, g.me.x - x0)
	var v0: float = g.me.v; key(KEY_DOWN, true); await wait(0.8); ok("brake slows", g.me.v < v0 - 6, g.me.v - v0); key(KEY_DOWN, false); await wait(4)
	key(KEY_LEFT, true); await wait(0.25); key(KEY_SPACE, true); var big := 0.0; var t0: float = g.time
	while g.time < t0 + 0.55: await get_tree().process_frame; big = max(big, absf(g.me.yaw - g.phi))
	ok("handbrake slides the tail", big > 0.15, big); await pic("slide"); key(KEY_SPACE, false); key(KEY_LEFT, false); await wait(2); ok("slide recovers", absf(g.me.yaw) < 0.12, g.me.yaw)
	var b: Vector2 = g.hud.size;  touch(Vector2(200, 500), true); var d := InputEventScreenDrag.new(); d.position = Vector2(270, 500); d.index = 0; Input.parse_input_event(d); x0 = g.me.x; await wait(0.5); touch(Vector2(b.x - 90, b.y - 175), true, 1); await wait(0.1); ok("touch steer and brake", g.input_steer > 0.8 and g.braking, g.input_steer); await pic("touch"); touch(Vector2(270, 500), false); touch(Vector2(b.x - 90, b.y - 175), false, 1)
	for k in 3: key(KEY_L, true); key(KEY_L, false); await get_tree().process_frame
	ok("look key cycles back", g.look == 0, g.look)
	await wait(25); ok("hands off stays on the road", g.me.x >= -5.76 and g.me.x <= 7.56, g.me.x)
	g.demo = true; var caught := 0; var was := false; var far := 0.0; var bad := 0; t0 = g.time; var lo := 99.0; var chunks_min := 99
	while g.time < t0 + 400:
		await get_tree().process_frame
		if g.busted and not was: caught += 1; print("  caught at %.0f s" % (g.time - t0))
		was = g.busted; far = max(far, g.sus.s - g.me.s); if not g.busted: lo = min(lo, g.sus.s - g.me.s)
		if is_nan(g.me.x) or g.me.position.y < -20 or absf(g.me.x) > 8: bad += 1
		chunks_min = min(chunks_min, g.road.chunks.size())
	ok("autopilot can catch suspects", caught >= 1, caught); ok("no broken positions over 400 s", bad == 0, bad); ok("suspect never falls behind or vanishes", lo > -60 and far < 420, [lo, far]); ok("road always built ahead", chunks_min >= 9, chunks_min); ok("nodes are cleaned up", get_tree().get_node_count() < 900, get_tree().get_node_count())
	print("distance driven %.1f km" % (g.me.s / 1000)); print("FAILS: %d" % fails); get_tree().quit(fails)
