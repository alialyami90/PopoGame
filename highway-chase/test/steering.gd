extends Node
## Checks both kinds of steering with drivers that react like people: they look ahead, answer a quarter of a second late and
## are a little off. Use it after changing the numbers in steering.gd.
## Run: godot --headless --fixed-fps 60 res://test/steering.tscn    ("-- part=0" to 3 runs one quarter, so four can run side by side)
const LATE := 15      # frames between seeing and steering
class Driver extends "res://main.gd":
	var hands := "off"; var tx := 0.0; var seen := []; var touch_x := 0.0; var wall := 0; var off := 0.0; var n := 0
	func _suspect(_dt: float): sus.s = me.s + 120
	func _traffic(_dt: float): pass
	func _drive(dt: float):
		if hands not in ["off", "hold"]:
			# a driver steers by the angle between the car's nose and a point a second up the road, and by how fast that angle changes
			var far := maxf(me.v, 10.0) * 1.0; var bow := 0.0
			for k in 8: bow += road.curvature(me.s + far * k / 8.0) * (8 - k) / 8.0 * far / 8.0   # how far the road turns away up to that point
			var see := (tx - me.x) / far + bow - me.yaw
			seen.append(see); var was: float = seen[0]; if seen.size() > LATE: seen.pop_front()
			var rate: float = (seen[-1] - seen[0]) / (seen.size() * dt) if seen.size() > 2 else 0.0
			var want := clampf((was * 2.2 + rate * 0.35) / Steering.most(me.v) + sin(time * 2.3) * 0.06, -1, 1)
			if hands == "keys": want = signf(want) if fmod(time, 0.25) / 0.25 < absf(want) / Steering.KEYS and absf(want) > 0.08 else 0.0   # taps a key, longer for more
			for k in [KEY_LEFT, KEY_RIGHT]: _press(k, want * (1 if k == KEY_RIGHT else -1) > 0 and hands == "keys")
			thumb.id = 9 if hands == "thumb" else -1; thumb.steer = want if hands == "thumb" else 0.0
		super(dt); n += 1; off = maxf(off, absf(me.x - tx)); wall += 1 if audio.scraping else 0
	func _press(k: int, down: bool):
		if Input.is_physical_key_pressed(k) == down: return
		var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
var g: Driver; var fails := 0
func ok(n: String, c: bool, v = ""): print(("PASS " if c else "FAIL ") + n + "  " + str(v)); fails += 0 if c else 1
func wait(t: float): var t0: float = g.time; while g.time < t0 + t: await get_tree().process_frame
func fresh(hands: String, lane := 1):
	g.hands = "keys"; for k in [KEY_LEFT, KEY_RIGHT]: g._press(k, false)
	g.hands = hands; g.thumb.release(); g.seen = []; g.tx = Highway.LANES[lane]; g.me.x = g.tx; g.me.yaw = 0; g.phi = 0; g.input_steer = 0; g.wheel.turn = 0; g.me.twist = 0; g.me.v = 45; g.wall = 0; g.off = 0; g.n = 0
func _ready():
	var part := -1
	for a in OS.get_cmdline_user_args(): if a.begins_with("part="): part = int(a)
	Settings.path = "user://steering_test%d.cfg" % part; DirAccess.remove_absolute(Settings.path); Settings.reset()
	g = Driver.new(); add_child(g); await wait(8)
	ok("free steering is the default", not Settings.assisted)
	if part <= 0: await _modes()
	for level in [1, 3, 5]:
		if part >= 0 and part != (level + 1) / 2: continue
		Settings.sensitivity = level
		for hands in ["thumb", "keys"]:
			fresh(hands); await wait(60); ok("free: a late driver holds the lane, %s, sensitivity %d" % [hands, level], g.wall == 0 and g.off < 3.5, "furthest off %.2f m, top speed %.0f" % [g.off, g.me.v])
			fresh(hands, 0); await wait(3); g.tx = 3.7; var t0 := g.time; while g.me.x < 2.9 and g.time < t0 + 6: await get_tree().process_frame
			var took := g.time - t0; await wait(3); ok("free: crosses two lanes and settles, %s, %d" % [hands, level], took < 3.0 and absf(g.me.x - 3.7) < 1.6, "%.1f s, %.2f m off" % [took, g.me.x - 3.7])
	DirAccess.remove_absolute(Settings.path); print("FAILS: %d" % fails); get_tree().quit(fails)
func _modes():
	g.me.s = 1180; fresh("off"); await wait(4); ok("free: hands off runs wide in a bend", g.wall > 0 and absf(g.me.x) > 4, [g.me.x, g.wall])
	await wait(20); ok("free: hands off never gets stuck", g.me.v > 12, g.me.v)
	for hands in ["thumb", "keys"]:   # round one car and back: how long from holding one way until the car moves the other way
		g.me.s = 400; fresh("off"); g.hands = "hold"; var was: float = [0.5, Steering.KEYS][int(hands == "keys")]; g.thumb.id = 9 if hands == "thumb" else -1; if hands == "keys": g.thumb.pads.on = {0: "right"}
		g.thumb.steer = was; await wait(0.45); g.thumb.steer = -was; if hands == "keys": g.thumb.pads.on = {0: "left"}
		var t0: float = g.time; while g.phi > 0 and g.time < t0 + 5: await get_tree().process_frame
		ok("free: quick change of direction, " + hands, g.time - t0 < 0.6, "%.2f s" % (g.time - t0)); g.thumb.release()
	Settings.sensitivity = 3; Settings.assisted = true; fresh("off"); await wait(20); ok("assisted: hands off follows the road", g.me.v > 48, [g.off, g.me.v])
	Settings.sensitivity = 4; Settings.music = 2; Settings.save(); Settings.reset(); Settings.open(); ok("settings are saved", Settings.assisted and Settings.sensitivity == 4 and Settings.music == 2)
	Settings.reset(); DirAccess.remove_absolute(Settings.path); Settings.open()
