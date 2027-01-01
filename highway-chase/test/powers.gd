extends Node
## Uses every power-up in the real game with fake touches and keys, and checks what it does to the suspect.
## Run: godot --headless --fixed-fps 60 res://test/powers.tscn
## Only some parts, for running them side by side: add "-- only=pit,backup,helicopter,spikes,edges,long"
## Pictures, with a display: add "-- pics" (all) or "-- pics=pit,spikes", and "look=0..1"
const DT := 1.0 / 60.0
var g; var fails := 0; var pics := []; var parts := Powerups.KIT.keys() + ["edges", "long"]
func ok(n: String, c: bool, v = ""): print(("PASS " if c else "FAIL ") + n + "  " + str(v)); fails += 0 if c else 1
func frame(): await get_tree().process_frame
func wait(t: float): var t0: float = g.time; while g.time < t0 + t: await frame()
func until(f: Callable, limit: float) -> bool:
	var t0: float = g.time
	while g.time < t0 + limit:
		if f.call(): return true
		await frame()
	return f.call()
func pic(id: String, n: String):
	if not (id in pics): return
	RenderingServer.render_loop_enabled = true
	for k in 4: await frame()
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://power_%s_%s.png" % [id, n]); RenderingServer.render_loop_enabled = false
func tap(id: String):  # a real touch on the button
	var b = g.power.buttons; var e := InputEventScreenTouch.new(); e.position = get_viewport().get_screen_transform() * b.centre(b.ids().find(id)); e.pressed = true; e.index = 3; Input.parse_input_event(e); await frame()
	e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await frame()
func fresh(gap := 30.0, clear := true):  # a healthy suspect close ahead
	g.busted = false; g.damage = 0.0; g.power._fresh_suspect(); Engine.time_scale = 1.0; g.me.v = 44; g.sus.v = 44; g.me.x = 0; g.me.yaw = 0; g.phi = 0; g.sus.s = g.me.s + gap; g.sus.x = 0; g.sus.vx = 0; g.sus.lane = 1
	if clear: for c in g.traffic: if c.s < g.me.s + 400: c.s += 450
	for id in g.power.cool: g.power.cool[id] = 0.0
func _ready():
	Profile.path = "user://powers_test.cfg"; Profile.loaded = true; for id in Powerups.KIT: Profile.owned[id] = true   # all four, without touching the real save
	if DisplayServer.get_name() == "headless": get_window().size = Vector2i(720, 1280)
	for a in OS.get_cmdline_user_args():
		if a == "pics": pics = Powerups.KIT.keys()
		elif a.begins_with("only="): parts = Array(a.trim_prefix("only=").split(","))
		elif a.begins_with("pics="): pics = Array(a.trim_prefix("pics=").split(","))
	if pics: RenderingServer.render_loop_enabled = false
	g = load("res://main.tscn").instantiate(); add_child(g); g.demo = true; g.wanted.harm = 1.0; var P: Powerups = g.power; await wait(3)
	if pics: parts = pics
	for id in parts: await call("_" + id, P)
	print("FAILS: %d" % fails); get_tree().quit(fails)

func _pit(P: Powerups):
	fresh(24); await tap("pit"); ok("pit: tap arms it", P.armed > 0, P.armed); ok("pit: tap does not steer", not g.thumb.held())
	await until(func(): return g.sus.s - g.me.s < 11, 8); await pic("pit", "armed")
	# healthy suspect: loses control, swings back and drives on
	ok("pit: contact sends the suspect sliding", await until(func(): return P.slide != null, 10)); var v0: float = g.sus.v; var big := 0.0; var back := 0.0; var close := 99.0; var n := 0; var t0: float = g.time; var way: float = P.slide.side if P.slide else 1.0
	while P.slide:
		big = maxf(big, -g.sus.yaw * way); back = maxf(back, g.sus.yaw * way); close = minf(close, g.sus.s - g.me.s); await frame(); n += 1
		if n in [14, 34, 60, 90]: await pic("pit", "slide%d" % n)
	ok("pit: nose swings well out, never right round", big > 0.45 and big < 1.5, rad_to_deg(big)); ok("pit: swings back the other way or settles", back < 0.8, rad_to_deg(back)); ok("pit: control is back within 5 s", g.time - t0 < 5.1 and absf(g.sus.yaw) < 0.1, g.time - t0); ok("pit: it loses speed", g.sus.v < v0 - 4, [v0, g.sus.v])
	ok("pit: player stays behind", close > 3.5, close); ok("pit: chase goes on", not g.busted and g.damage >= 0.15 and g.damage < 0.96, g.damage); ok("pit: now recharging", not P.use("pit"), P.cool.pit); await wait(2); ok("pit: suspect drives on", g.sus.v > 25 and P.slide == null, g.sus.v)
	# nearly as good as beaten, but not quite: a PIT alone must not end it
	fresh(20); g.damage = 0.85; await tap("pit"); await until(func(): return P.slide != null or g.damage > 0.86, 10); ok("pit: 15% left is not enough to end it", P.slide != null and not P.wrecked and not g.busted, g.damage); await until(func(): return P.slide == null, 7)
	# 10% left: spins out and that is the end
	fresh(20); g.damage = 0.9; await tap("pit"); ok("pit: 10% left spins it out", await until(func(): return P.slide != null, 10) and P.wrecked, g.damage); big = 0.0; n = 0; t0 = g.time; ok("pit: slow motion", await until(func(): return Engine.time_scale < 1, 0.2))
	while P.slide:
		big = maxf(big, absf(g.sus.yaw)); await frame(); n += 1
		if n in [20, 60, 110, 170, 240]: await pic("pit", "spin%d" % n)
	ok("pit: turns past sideways", big > 1.9, rad_to_deg(big)); ok("pit: stops, and the chase is over", g.busted and g.sus.v < 1 and g.time - t0 < 9, g.time - t0); ok("pit: on the road", g.sus.x > -6 and g.sus.x < 8, g.sus.x); var yaw: float = g.sus.yaw; await wait(1.5); await pic("pit", "end"); ok("pit: stays how it stopped", g.sus.yaw == yaw and Engine.time_scale == 1.0); ok("pit: no power-ups now", not P.use("spikes"))
	ok("pit: a new suspect drives normally", await until(func(): return not g.busted, 12) and not P.wrecked); await wait(1); ok("pit: new suspect is moving straight", g.sus.v > 20 and absf(g.sus.yaw) < 0.5, [g.sus.v, g.sus.yaw])
	# without steering, the car waits at the suspect's rear corner instead of shooting past
	g.demo = false; fresh(20); P.armed = 7.0; var past := 99.0
	while P.armed > 0.1: past = minf(past, g.sus.s - g.me.s); await frame()
	ok("pit: waits beside the rear wheel", past > 1.0, past); await until(func(): return P.slide == null, 6); await wait(1.0); g.demo = true
	# a dead-centre hit must stay an ordinary ram
	fresh(8); P.armed = 5.0; g.me.x = g.sus.x; g.me.s = g.sus.s - 5.0; ok("pit: dead-centre hit is not a PIT", not P.pit_hit()); P.armed = 0.0

func _backup(P: Powerups):
	fresh(45); await tap("backup"); var d0: float = g.damage; ok("backup: car appears behind the player", P.unit != null and P.unit.s < g.me.s, P.unit.s - g.me.s)
	g.sus.mat.get_shader_parameter("hurt"); g.demo = false; var me_hold := func(): g.me.v = minf(g.me.v, g.sus.v + clampf((g.sus.s - 24 - g.me.s), -8, 3))
	var hits := 0; var seen := 0; var overlap := 0; var t0: float = g.time
	while P.unit and g.time < t0 + 40:
		me_hold.call(); await frame(); if P.unit == null: break
		hits = P.unit_st.hits
		if hits > seen: seen = hits; await pic("backup", "hit%d" % hits)
		if absf(P.unit.s - g.me.s) < 5.0 and absf(P.unit.x - g.me.x) < 1.7: overlap += 1
	ok("backup: three hits", hits == 3, hits); ok("backup: damage done", g.damage - d0 >= 0.26, g.damage - d0); ok("backup: leaves", P.unit == null, g.time - t0); ok("backup: never inside the player", overlap == 0, overlap); g.demo = true

func _helicopter(P: Powerups):
	fresh(22); g.demo = false; await tap("helicopter"); var hits := 0; var fired := 0; var t0: float = g.time; var low := 99.0; var bridge := 0; var caps0: int = g.caps.size(); var flash := 0
	while P.heli and g.time < t0 + 45:
		g.me.v = minf(g.me.v, g.sus.v + clampf((g.sus.s - 15 - g.me.s), -8, 3)); await frame(); if P.heli == null: break
		var st: Dictionary = P.heli_st; hits = st.hits; low = minf(low, st.h); if st.fired > fired: fired = st.fired; flash += 1 if P.heli_parts.flash.visible or st.flash > 0 else 0; await pic("helicopter", "shot%d" % fired)
		for k in range(int(st.s / 48) - 1, int(st.s / 48) + 2): for o in [[Highway.has_gantry(k), 30], [Highway.has_overpass(k), 24]]: if o[0] and absf(k * 48 + o[1] - st.s) < 5 and st.h < 8.3: bridge += 1
	ok("helicopter: four shots, three hits", fired == 4 and hits == 3, [fired, hits]); ok("helicopter: damage done", g.damage >= 0.23, g.damage); ok("helicopter: never touches the car", low > 3.5, low); ok("helicopter: leaves", P.heli == null, g.time - t0); ok("helicopter: clears bridges and signs", bridge == 0, bridge); ok("helicopter: shots knock no hubcaps off", g.caps.size() <= caps0, g.caps.size()); g.demo = true

func _spikes(P: Powerups):
	fresh(20); g.demo = false; await tap("spikes"); var v0: float = g.sus.v; var mv := 99.0; ok("spikes: laid ahead of the suspect", P.strip_st.s > g.sus.s + 100)
	var near := func(f: Callable) -> bool: g.me.v = minf(g.me.v, g.sus.v + clampf(g.sus.s - 18 - g.me.s, -8, 3)); return f.call()   # follow 18 m behind
	await until(near.bind(func(): return P.strip_st.phase == "out" and P.strip_st.s - g.sus.s < 9), 12); await pic("spikes", "ahead")
	var caps0: int = g.caps.size(); ok("spikes: tyres burst", await until(near.bind(func(): return P.flat), 12)); ok("spikes: nothing flies off", g.caps.size() <= caps0 and P.strip.multimesh.visible_instance_count == Powerups.PIECES, g.caps.size()); await pic("spikes", "burst")
	var t0: float = g.time
	while g.time < t0 + 3: mv = minf(mv, g.sus.v); await frame(); if absf(g.time - t0 - 1.5) < 0.009: await pic("spikes", "rims")
	ok("spikes: player is not thrown past", g.sus.s > g.me.s - 1, g.sus.s - g.me.s); ok("spikes: suspect slows", mv < v0 - 8, [v0, mv]); ok("spikes: damage done", g.damage >= 0.2, g.damage); ok("spikes: cleared away", await until(func(): return P.strip_st.is_empty(), 12)); ok("spikes: parked car removed", P.strip_car == null); g.demo = true

func _edges(P: Powerups):
	fresh(30); var k := InputEventKey.new(); k.physical_keycode = KEY_1; k.pressed = true; Input.parse_input_event(k); await frame(); await frame(); ok("key 1 arms the PIT", P.armed > 0)
	await until(func(): return P.armed <= 0 or P.slide != null, 12); await wait(5)
	fresh(40); P.use("helicopter"); P.use("backup"); P.use("spikes"); g.damage = 0.9
	ok("stopping the suspect sends everyone home", await until(func(): return g.busted, 30) and await until(func(): return P.unit == null and P.heli == null, 20), [P.unit, P.heli]); ok("no power-ups on a stopped suspect", not g.busted or not P.use("pit"))
	await until(func(): return not g.busted, 15); await frame(); await frame(); ok("new suspect has tyres", not P.flat and g.sus.wheels[0].get_child(0).scale == Vector3.ONE)
	g.hud.visible = false; ok("buttons are off while the chase screen is hidden", not P.hit(P.buttons.centre(0))); g.hud.visible = true
func _long(P: Powerups):  # everything, as often as possible, for five minutes of autopilot
	fresh(40, false); var t0: float = g.time; var used := {}; var bad := 0; var caught := 0; var was := false; var lo := 0.0
	while g.time < t0 + 300:
		await frame()
		for id in Powerups.KIT: if P.use(id): used[id] = used.get(id, 0) + 1
		for c in [g.me, g.sus] + P.cars(): if is_nan(c.x) or absf(c.x) > 8 or is_nan(c.s): bad += 1
		lo = minf(lo, g.sus.s - g.me.s); if g.busted and not was: caught += 1
		was = g.busted
	ok("five minutes with everything in use", bad == 0 and used.size() == 4, used); ok("suspect is never lost behind", lo > -60, lo); ok("suspects are caught", caught > 2, caught); ok("nodes are cleaned up", get_tree().get_node_count() < 900, get_tree().get_node_count())
