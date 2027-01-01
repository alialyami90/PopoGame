extends Node3D
## Highway chase proof of concept: driving, suspect, traffic, camera, light and sound.

const LOOKS := Gfx.LOOKS  # colours, light and effects live in gfx.gd

var road := Highway.new(); var me: Car; var sus: Car; var traffic: Array[Car] = []
var cam := Camera3D.new(); var gfx := Gfx.new()
var look := 0; var retro := false; var clean := false; var demo := false
var time := 0.0; var damage := 0.0; var busted := false; var bust_t := 0.0; var msg := ""; var msg_t := 0.0; var hit_cd := 0.0
var input_steer := 0.0; var phi := 0.0; var sliding := false; var braking := false
var cam_x := 0.0; var cam_yaw := 0.0; var cam_back := 8.0; var shake := 0.0; var fov := 47.0
var touched := false; var steer_id := -1; var brake_id := -1; var steer_from := Vector2.ZERO; var steer_now := Vector2.ZERO
var caps := []
var snd := {}; var rng := RandomNumberGenerator.new(); var shots := []; var hud: Control

func _ready():
	rng.seed = 7
	for a in OS.get_cmdline_user_args():
		if a == "demo": demo = true
		elif a == "clean": clean = true
		elif a == "retro": retro = true
		elif a.begins_with("look="): look = int(a.trim_prefix("look="))
		elif a.begins_with("shots="): for q in a.trim_prefix("shots=").split(","): shots.append(float(q))
	_fit_window(); add_child(road); road.setup(); cam.far = 900; cam.near = 0.2; add_child(cam); cam.make_current()
	me = Car.make("police"); me.s = 110; me.x = 0; me.v = 34; add_child(me)
	sus = Car.make("suspect"); sus.s = 165; sus.x = 3.7; sus.v = 40; sus.lane = 2; add_child(sus)
	var kinds := ["sedan", "wagon", "pickup", "sedan", "truck", "wagon", "sedan", "pickup", "sedan", "truck", "wagon", "sedan", "sedan", "pickup"]
	for i in kinds.size():
		var c := Car.make(kinds[i], Car.PAINTS[(i * 5 + 1) % Car.PAINTS.size()] if kinds[i] != "truck" else ["d8ccb0", "b9c0b4"][i % 2]); c.dir = 1.0 if i < 8 else -1.0
		add_child(c); traffic.append(c); _respawn(c, me.s + 40 + i * 42 if i < 8 else me.s + 60 + (i - 8) * 75)
	add_child(gfx); gfx.setup(self, road); _sounds(); road.fill(me.s); set_look(look); _say("CATCH THE SUSPECT", 3.0)
	var l2 := CanvasLayer.new(); l2.layer = 1; add_child(l2); hud = load("res://hud.gd").new(); hud.g = self; hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; l2.add_child(hud)
	_camera(1.0)

func _fit_window():  # on a PC, a phone-shaped window as tall as the screen allows; --resolution still wins
	var w := get_window(); var base := Vector2i(540, 960)
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless" or w.size != base or not shots.is_empty(): return
	var room := DisplayServer.screen_get_usable_rect(w.current_screen); var tall := int(room.size.y * 0.92)
	w.size = Vector2i(tall * 9 / 16, tall); w.position = room.position + (room.size - w.size) / 2

func set_look(i: int): look = posmod(i, LOOKS.size()); gfx.apply(look, retro)

func _sounds():
	for d in [["engine", -9.0], ["siren", -15.0], ["skid", -60.0], ["wind", -20.0], ["scrape", -60.0], ["hit1", -4.0], ["hit2", -4.0]]:
		var st: AudioStreamWAV = load("res://sounds/%s.wav" % d[0]); var p := AudioStreamPlayer.new()
		if not d[0].begins_with("hit"): st.loop_mode = AudioStreamWAV.LOOP_FORWARD; st.loop_end = int(st.get_length() * st.mix_rate)
		p.stream = st; p.volume_db = d[1]; add_child(p); snd[d[0]] = p
		if not d[0].begins_with("hit"): p.play()

func _say(t: String, d: float): msg = t; msg_t = d
func _respawn(c: Car, at_s: float):
	c.s = at_s; c.lane = rng.randi_range(0, 2); c.cruise = rng.randf_range(23, 29) if c.kind != "truck" else 22.0; c.v = c.cruise; c.yaw = 0; c.vx = 0; c.wobble = 0
	if c.dir > 0:
		for q in 3:
			var ok := true
			for o in traffic: if o != c and o.dir > 0 and o.lane == c.lane and absf(o.s - c.s) < 26: ok = false
			if ok: break
			c.lane = (c.lane + 1) % 3
	else: c.v = 27
	c.x = Highway.LANES[c.lane] if c.dir > 0 else 2 * Highway.MEDIAN - Highway.LANES[c.lane]

# ---------------------------------------------------------------- input
func _input(e: InputEvent):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_L: set_look(look + 1)
		elif e.physical_keycode == KEY_P: retro = not retro; set_look(look)
		elif e.physical_keycode == KEY_H: clean = not clean
	elif e is InputEventScreenTouch:
		var W := hud.size.x
		if e.pressed:
			if e.position.x > W - 300 and e.position.y < 54: set_look(look + 1)
			elif e.position.x > W - 300 and e.position.y < 100: retro = not retro; set_look(look)
			elif e.position.x < W * 0.55: touched = true; steer_id = e.index; steer_from = e.position; steer_now = e.position
			else: touched = true; brake_id = e.index
		else:
			if e.index == steer_id: steer_id = -1
			if e.index == brake_id: brake_id = -1
	elif e is InputEventScreenDrag and e.index == steer_id: steer_now = e.position
func _key(a: int, b: int) -> bool: return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

func _free(c: Car, l: int, ahead: float, behind: float) -> bool:
	for o in traffic: if o.dir > 0 and absf(o.x - Highway.LANES[l]) < 2.4 and o.s - c.s < ahead and o.s - c.s > -behind: return false
	return true
func _pick_lane(c: Car, want: int, ahead: float) -> int:
	if _free(c, want, ahead, 7) and (absi(want - c.lane) < 2 or _free(c, 1, 16, 7)): return want
	var best := c.lane; var score := -1e9
	for l in 3:
		var clear := 140.0
		for o in traffic: if o.dir > 0 and absf(o.x - Highway.LANES[l]) < 2.4 and o.s > c.s - 7: clear = min(clear, o.s - c.s)
		var sc := clear - absf(Highway.LANES[l] - c.x) * 5.0 - absi(l - want) * 6
		if sc > score: score = sc; best = l
	return best

# ---------------------------------------------------------------- simulation
func _process(d: float):
	var dt: float = min(d, 0.05); time += dt; msg_t -= dt; hit_cd -= dt
	_drive(dt); _suspect(dt); _traffic(dt); _collide(dt)
	if Vector2(me.position.x, me.position.z).length() > 1500:
		var moved := road.rebase(me.s); gfx.rebase(moved)
	road.update(me.s)
	me.place(road, dt); sus.place(road, dt); for c in traffic: c.place(road, dt)
	_fx(dt); _camera(dt); gfx.step(dt); _audio()
	if not shots.is_empty():
		# screenshot tests only (needs --fixed-fps): skip drawing until just before each capture
		RenderingServer.render_loop_enabled = time > shots[0] - 0.25
		if time >= shots[0]: _shot()

func _shot():
	var t: float = shots.pop_front(); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shot_%d_%s%s.png" % [look, t, "_r" if retro else ""])
	if shots.is_empty(): get_tree().quit()

func _drive(dt: float):
	var want := 0.0; var brake := false; var hand := false
	if demo:
		var l := _pick_lane(me, sus.lane, 55); me.lane = l; var tx: float = Highway.LANES[l]
		if sus.s - me.s < 26 and _free(me, l, 30, 3): tx = sus.x
		want = clampf((tx - me.x) * 0.16 - phi * 3.2, -1, 1); hand = fmod(time, 9.0) > 7.9 and fmod(time, 9.0) < 8.5 
		for o in traffic: if o.dir > 0 and absf(o.x - me.x) < 1.9 and o.s - me.s > 0 and o.s - me.s < 20: brake = true
	else:
		want = float(_key(KEY_RIGHT, KEY_D)) - float(_key(KEY_LEFT, KEY_A)); brake = _key(KEY_DOWN, KEY_S) or brake_id >= 0; hand = Input.is_physical_key_pressed(KEY_SPACE)
		if steer_id >= 0: want = clampf((steer_now.x - steer_from.x) / 70.0, -1, 1)
		var js := Input.get_joy_axis(0, JOY_AXIS_LEFT_X); if absf(js) > 0.15: want = js
	input_steer = move_toward(input_steer, want, dt * (4.2 if absf(want) > absf(input_steer) else 6.0)); me.steer = input_steer; braking = brake
	var top := 55.0; var acc: float = 9.5 * (1.0 - pow(me.v / top, 2)) if not brake else -15.0
	if hand: acc = -5.0
	if busted: acc = clampf((min(sus.s - 13 - me.s, 60) * 0.5 + sus.v - me.v) * 2, -12, 6)
	me.v = max(0.0, me.v + acc * dt - absf(me.yaw - phi) * 9 * dt)
	# heading swings first, the heavy car's path follows: that lag is the slide
	var k := road.curvature(me.s); var out := -k * me.v * 0.22; var auth := clampf(me.v / 12, 0, 1) * (0.62 - 0.0055 * me.v)
	me.yaw += (input_steer * auth * (2.0 if hand else 1.0) * 1.5 + out - me.yaw * (2.4 if not hand else 0.7)) * dt
	phi = lerpf(phi, me.yaw, 1 - exp(-(5.2 if not hand else 1.5) * dt)) + out * dt * 0.5
	me.yaw = clampf(me.yaw, -0.75, 0.75); me.x += sin(phi) * me.v * dt; me.s += cos(phi) * me.v * dt
	sliding = absf(me.yaw - phi) > 0.055 and me.v > 12 or (brake and me.v > 14)
	var lo := -5.75; var hi := 7.55; var scrape := false
	if me.x < lo or me.x > hi:
		var side := signf(me.x); var imp := absf(sin(phi) * me.v); me.x = clampf(me.x, lo, hi); scrape = true
		if imp > 2.5: _bang(imp * 0.10, 1); _pop_cap(me, 0 if side < 0 else 1)
		phi = -phi * 0.3; me.yaw = me.yaw * 0.3 - side * 0.02; me.v = max(8.0, me.v - 5 * dt - imp * 0.5)
		if me.v > 10: gfx.scrape(me, side)
	_vol("scrape", -12.0 if scrape and me.v > 10 else -60.0, dt)

func _suspect(dt: float):
	var gap := sus.s - me.s
	if busted:
		bust_t += dt; sus.v = move_toward(sus.v, 0, 9 * dt); var t := 6.9; sus.vx = (t - sus.x) * 1.1 * clampf(sus.v / 8, 0, 1); sus.x += sus.vx * dt; sus.s += sus.v * dt; sus.yaw = lerpf(sus.yaw, 0.16 if sus.v < 12 else sus.vx * 0.05, dt * 3)
		if bust_t > 9: busted = false; damage = 0; sus.s = me.s + 190; sus.x = 0; sus.lane = 1; sus.v = 46; sus.mat.set_shader_parameter("hurt", 0.0); _say("NEW SUSPECT SPOTTED", 2.6)
		return
	var nerve := 0.5 + 0.5 * sin(time * 0.37) # bolder and sloppier in waves, so you get chances
	var goal := 41.5 + 7.0 * nerve - damage * 4.0 + clampf((38 - gap) * 0.14, -9, 4)
	if fmod(time, 2.6) < dt: sus.lane = _pick_lane(sus, clampi(sus.lane + rng.randi_range(-1, 1), 0, 2), 60)
	if not _free(sus, sus.lane, 42, 0): sus.lane = _pick_lane(sus, sus.lane, 60)
	if gap < 14 and gap > 4 and fmod(time, 1.3) < dt: sus.lane = _pick_lane(sus, 0 if me.x > sus.x else 2, 40)
	if not _free(sus, sus.lane, 15, 0): goal = 30
	if gap < -4: goal = max(goal, me.v + 9) # never lets itself drop behind
	sus.v += clampf(goal - sus.v, -13 * dt, 10 * dt); var old := sus.vx
	var tv: float = clampf((Highway.LANES[sus.lane] - sus.x) * 1.9, -8, 8); sus.vx = lerpf(sus.vx, tv, 1 - exp(-3.2 * dt)); sus.x = clampf(sus.x + sus.vx * dt, -5.8, 7.5); sus.s += sus.v * dt
	sus.steer = clampf((sus.vx - old) / max(dt, 0.001) * 0.035, -1, 1); sus.yaw = lerpf(sus.yaw, sus.vx / max(sus.v, 10) * 1.9 + sus.steer * 0.05, 1 - exp(-7 * dt))

func _traffic(dt: float):
	for c in traffic:
		c.wobble = lerpf(c.wobble, 0, dt * 2.0)
		if c.dir > 0:
			var goal := c.cruise
			for o in traffic: if o != c and o.dir > 0 and absf(o.x - c.x) < 2 and o.s > c.s and o.s - c.s < 20: goal = min(goal, o.v - 2)
			c.v = move_toward(c.v, goal, 5 * dt); var tv := clampf((Highway.LANES[c.lane] - c.x) * 0.9, -2.2, 2.2); c.vx = lerpf(c.vx, tv, 1 - exp(-2.2 * dt)); c.x = clampf(c.x + c.vx * dt, -5.8, 7.5); c.yaw = c.vx / max(c.v, 8) * 1.2; c.s += c.v * dt
			if c.s < me.s - 60 or c.s > me.s + 620: _respawn(c, me.s + rng.randf_range(380, 480))
		else:
			c.s -= c.v * dt
			if c.s < me.s - 40: _respawn(c, me.s + rng.randf_range(440, 560))

func _collide(_dt: float):
	if not busted and absf(sus.s - me.s) < me.half + sus.half and absf(sus.x - me.x) < 1.95:
		var rel := absf(me.v - sus.v) + absf(sin(phi) * me.v - sus.vx) * 0.8; var side := signf(sus.x - me.x + 0.001); var behind := sus.s > me.s
		if absf(sus.x - me.x) > 1.5: sus.vx += side * 4.5; me.x -= side * 0.12; phi -= side * 0.02
		else: var m := me.v; me.v = min(me.v, sus.v) - 2.5; sus.v = max(sus.v, m) + (2.0 if behind else 0.0); me.s = sus.s - (me.half + sus.half + 0.05) * (1 if behind else -1); sus.vx += rng.randf_range(-4, 4)
		if hit_cd <= 0: hit_cd = 0.5; damage += 0.09 + clampf(rel * 0.012, 0, 0.16); _bang(0.5 + rel * 0.05, 2); gfx.crash(me, sus, clampf(rel * 0.06, 0.15, 1)); _pop_cap(sus, rng.randi_range(0, 3)); sus.mat.set_shader_parameter("hurt", clampf(damage, 0, 1))
		if damage >= 1.0: busted = true; bust_t = 0; _say("SUSPECT STOPPED", 4.0)
	for c in traffic:
		if c.dir < 0: continue
		for a in [me, sus]:
			if absf(c.s - a.s) < c.half + a.half and absf(c.x - a.x) < 1.95:
				var side := signf(c.x - a.x + 0.001)
				if absf(c.x - a.x) > 1.5: c.vx += side * 3; a.x -= side * 0.1
				elif a.s < c.s: var dv: float = a.v - c.v; c.v += max(0, dv) * 0.6; a.v = max(8.0, a.v - max(0, dv) * 0.55 - 1); a.s = c.s - c.half - a.half - 0.05; c.vx += side * 3.5; c.wobble = side * clampf(dv * 0.018, 0, 0.4)
				if a == me and hit_cd <= 0: hit_cd = 0.4; _bang(0.8, 1); gfx.crash(me, c, 0.5); _pop_cap(c, rng.randi_range(0, 3))

func _bang(f: float, n: int):
	if demo: print("t=%.1f hit damage=%.2f" % [time, damage])
	shake = min(1.2, shake + f); me.bounce_v += 0.6; var p: AudioStreamPlayer = snd["hit%d" % n]; p.volume_db = -14 + 10 * clampf(f, 0, 1); p.pitch_scale = rng.randf_range(0.85, 1.15); p.play()
func _pop_cap(c: Car, w: int):  # a hubcap flies off, as it should
	if not c.hubs[w].visible: return
	c.hubs[w].visible = false; var m := MeshInstance3D.new(); m.mesh = c.hubs[w].mesh; m.material_override = Car.hub_mat; add_child(m); var side := 1.0 if w % 2 else -1.0
	caps.append({n = m, s = c.s, x = c.x + side, h = 0.4, v = c.v * 0.9, vx = side * rng.randf_range(1, 3), vh = rng.randf_range(2, 4.5), t = 0.0, r = 0.0})

func _fx(dt: float):
	_vol("skid", -15.0 if sliding else -60.0, dt)
	for c in caps.duplicate():
		c.t += dt; c.vh -= 14 * dt; c.h += c.vh * dt; c.s += c.v * dt; c.x += c.vx * dt; c.r += dt * 16; c.v *= exp(-0.5 * dt)
		if c.h < 0.2: c.h = 0.2; c.vh = absf(c.vh) * 0.5
		c.n.transform = road.frame(c.s, c.x, c.h) * Transform3D(Basis(Vector3.RIGHT, -c.r) * Basis(Vector3.BACK, sin(c.t * 7) * 0.5), Vector3.ZERO)
		if c.t > 5: c.n.queue_free(); caps.erase(c)

func _camera(dt: float):
	var e := 1 - exp(-7 * dt); cam_x = lerpf(cam_x, me.x, 1 - exp(-9 * dt)); cam_yaw = lerpf(cam_yaw, me.yaw * 0.42, e); shake = max(0.0, shake - dt * 2.6)
	# portrait: fov is the width of the view, so every phone sees the same lanes and taller ones see more sky and road
	var shape := get_viewport().get_visible_rect().size.aspect()
	cam_back = lerpf(cam_back, 7.6 + me.v * 0.016, e); fov = lerpf(fov, 43 + me.v * 0.17, e); cam.fov = rad_to_deg(2 * atan(tan(deg_to_rad(fov) / 2) / clampf(shape, 0.5, 0.8)))
	var j := Vector3(sin(time * 61), sin(time * 47 + 1), 0) * (shake * 0.07 + me.v * 0.00012)
	var p := road.at(max(0.0, me.s - cam_back * cos(cam_yaw)), cam_x * 0.86 - sin(cam_yaw) * cam_back, 3.7) + j; var t := road.at(me.s + 9, cam_x * 0.84 + sin(cam_yaw) * 8, 0.35) + j * 0.5
	cam.transform = Transform3D(Basis(), p).looking_at(t, Vector3.UP)

func _vol(n: String, db: float, dt: float): snd[n].volume_db = lerpf(snd[n].volume_db, db, 1 - exp(-14 * dt))
func _audio():
	var gear := 0.0; var g := [0.0, 13.0, 24.0, 37.0, 70.0]
	for k in 4: if me.v >= g[k] and me.v < g[k + 1]: gear = (me.v - g[k]) / (g[k + 1] - g[k])
	snd.engine.pitch_scale = lerpf(snd.engine.pitch_scale, 1.0 + gear * 1.15, 0.2); snd.wind.volume_db = -34 + me.v * 0.32; snd.siren.volume_db = -60.0 if busted and bust_t > 4 else -17.0
