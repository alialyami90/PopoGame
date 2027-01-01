extends Node3D
## Highway chase proof of concept: driving, suspect, traffic, camera, light and sound.

const LOOKS := Gfx.LOOKS  # colours, light and effects live in gfx.gd

var road := Highway.new(); var me: Car; var sus: Car; var traffic: Array[Car] = []
var cam := Camera3D.new(); var gfx := Gfx.new()
var look := 0; var retro := false; var clean := false; var demo := false
var time := 0.0; var damage := 0.0; var busted := false; var bust_t := 0.0; var msg := ""; var msg_t := 0.0; var hit_cd := 0.0
var input_steer := 0.0; var phi := 0.0; var sliding := false; var braking := false
var cam_x := 0.0; var cam_yaw := 0.0; var cam_back := 8.0; var shake := 0.0; var fov := 47.0
var thumb := Thumb.new(); var caps := []
var audio := CarAudio.new(); var snd := {}; var rng := RandomNumberGenerator.new(); var shots := []; var hud: Control; var power := Powerups.new()
var wanted := {}; var rules := Rules.new(self); var border := Border.new(); var report := Report.new(); var lunge := 0.0; var calm := 0.0; var fright := 0.0   # the suspect's entry in suspects.gd; lunge = seconds left of a swing at the police car, calm = until the next, fright = still fleeing from a hit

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
	if wanted.is_empty(): wanted = _whom()
	sus = Car.make(wanted.car); sus.mass = wanted.mass; sus.s = 165; sus.x = 3.7; sus.v = 40; sus.lane = 2; add_child(sus)
	var kinds := ["sedan", "wagon", "pickup", "sedan", "truck", "wagon", "sedan", "pickup", "sedan", "truck", "wagon", "sedan", "sedan", "pickup"]
	for i in kinds.size():
		var c := Car.make(kinds[i], Car.PAINTS[(i * 5 + 1) % Car.PAINTS.size()] if kinds[i] != "truck" else ["d8ccb0", "b9c0b4"][i % 2]); c.dir = 1.0 if i < 8 else -1.0
		add_child(c); traffic.append(c); _respawn(c, me.s + 40 + i * 42 if i < 8 else me.s + 60 + (i - 8) * 75)
	add_child(gfx); gfx.setup(self, road); _sounds(); road.fill(me.s); set_look(look); _say("CATCH THE SUSPECT", 3.0)
	var l2 := CanvasLayer.new(); l2.layer = 1; add_child(l2); hud = load("res://hud.gd").new(); hud.g = self; hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; l2.add_child(hud); l2.add_child(thumb)
	l2.add_child(report); report.setup(self); add_child(power); power.setup(self); add_child(border); border.setup(self)
	_camera(1.0)

func _whom() -> Dictionary: var w := Suspects.asked(); return w if not w.is_empty() else Suspects.wanted(4)   # menu.gd picks one by the player's progress

func _fit_window():  # on a PC, a phone-shaped window as tall as the screen allows; --resolution still wins
	var w := get_window(); var base := Vector2i(540, 960)
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless" or w.size != base or not shots.is_empty(): return
	var room := DisplayServer.screen_get_usable_rect(w.current_screen); var tall := int(room.size.y * 0.92)
	w.size = Vector2i(tall * 9 / 16, tall); w.position = room.position + (room.size - w.size) / 2

func set_look(i: int): look = posmod(i, LOOKS.size()); gfx.apply(look, retro)

func _sounds(): add_child(audio); audio.setup(sus); snd = audio.snd

func _say(t: String, d: float): msg = t; msg_t = d
func _respawn(c: Car, at_s: float):
	c.s = at_s; c.lane = rng.randi_range(0, 2); c.cruise = rng.randf_range(23, 29) if c.kind != "truck" else 22.0; c.v = c.cruise; c.yaw = 0; c.vx = 0; c.wobble = 0; c.twist = 0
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
		if e.pressed and power.hit(e.position): return
		if e.pressed and hud.tap(e.position): return
		thumb.press(e)
	elif e is InputEventScreenDrag: thumb.drag(e)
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
	_drive(dt); _suspect(dt); _traffic(dt); power.move(dt); _collide(dt)
	if Vector2(me.position.x, me.position.z).length() > 1500:
		var moved := road.rebase(me.s); gfx.rebase(moved)
	road.update(me.s)
	me.place(road, dt); sus.place(road, dt); for c in traffic: c.place(road, dt)
	power.tick(dt); rules.tick(dt); border.step(); _fx(dt); _camera(dt); gfx.step(dt); audio.update(dt, me, phi, braking, sus, traffic, not (busted and bust_t > 4))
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
		want = float(_key(KEY_RIGHT, KEY_D)) - float(_key(KEY_LEFT, KEY_A)); brake = _key(KEY_DOWN, KEY_S) or thumb.brake; hand = Input.is_physical_key_pressed(KEY_SPACE) or thumb.slide
		if thumb.held(): want = thumb.steer
		var js := Input.get_joy_axis(0, JOY_AXIS_LEFT_X); if absf(js) > 0.15: want = js
	input_steer = move_toward(input_steer, want, dt * (9.0 if thumb.held() else 4.2 if absf(want) > absf(input_steer) else 6.0)); me.steer = input_steer; braking = brake
	var top := 55.0; var acc: float = 9.5 * (1.0 - pow(me.v / top, 2)) if not brake else -15.0
	if hand: acc = -5.0
	if busted: acc = clampf((min(sus.s - 13 - me.s, 60) * 0.5 + sus.v - me.v) * 2, -12, 6)
	acc = rules.pace(power.pace(acc))
	me.v = max(0.0, me.v + acc * dt - absf(me.yaw - phi) * 9 * dt)
	# heading swings first, the heavy car's path follows: that lag is the slide
	var k := road.curvature(me.s); var out := -k * me.v * 0.22; var auth := clampf(me.v / 12, 0, 1) * (0.62 - 0.0055 * me.v)
	me.yaw += (input_steer * auth * (2.0 if hand else 1.0) * 1.5 + out - me.yaw * (2.4 if not hand else 0.7)) * dt
	phi = lerpf(phi, me.yaw, 1 - exp(-(5.2 if not hand else 1.5) * dt)) + out * dt * 0.5
	me.yaw += me.twist * dt; me.twist *= exp(-6.0 * dt)
	me.yaw = clampf(me.yaw, -0.75, 0.75); me.x += sin(phi) * me.v * dt; me.s += cos(phi) * me.v * dt
	sliding = absf(me.yaw - phi) > 0.055 and me.v > 12 or (brake and me.v > 14)
	var into := Contact.wall(me); var scrape := into != 0.0
	if scrape:
		var side := signf(into); var imp := maxf(0.0, sin(phi) * me.v * side); me.x -= into
		rules.scrape(dt)
		if imp > 2.5: rules.wall(imp); _bang(imp * 0.10, 1); _pop_cap(me, 0 if side < 0 else 1)
		if phi * side > 0: phi = -phi * 0.3
		# whichever end touches is pushed away from the wall: the nose swings out, or the tail does
		me.yaw = me.yaw * (0.3 if imp > 2.5 else 0.8) - (side * 0.02 if me.yaw * side > 0 else 0.0); me.v = max(minf(me.v, 8.0), me.v - 5 * dt - imp * 0.5)
		if me.v > 10: gfx.scrape(me, side)
	audio.scraping = scrape and me.v > 10

func _suspect(dt: float):
	sus.settle(dt)
	if power.suspect(dt): return
	var gap := sus.s - me.s
	if busted:
		bust_t += dt; sus.v = move_toward(sus.v, 0, 9 * dt); var t := 6.9; sus.vx = (t - sus.x) * 1.1 * clampf(sus.v / 8, 0, 1); sus.x += sus.vx * dt; sus.s += sus.v * dt; sus.x -= Contact.wall(sus); sus.yaw = lerpf(sus.yaw, 0.16 if sus.v < 12 else sus.vx * 0.05, dt * 3)
		if bust_t > 9: busted = false; damage = 0; sus.s = me.s + 190; sus.lane = _pick_lane(sus, 1, 40); sus.x = Highway.LANES[sus.lane]; sus.vx = 0; sus.yaw = 0; sus.wobble = 0; sus.twist = 0; sus.v = 46; sus.mat.set_shader_parameter("hurt", 0.0); _say("NEW SUSPECT SPOTTED", 2.6)
		return
	var nerve := 0.5 + 0.5 * sin(time * 0.37) # bolder and sloppier in waves, so you get chances
	var goal: float = wanted.pace + wanted.swing * nerve - damage * 4.0 + clampf((38 - gap) * 0.14, -wanted.ease, 4) - clampf((gap - 300) * 0.2, 0, 20)  # never so far off that it leaves the built road
	if fmod(time, wanted.every) < dt: sus.lane = _pick_lane(sus, clampi(sus.lane + rng.randi_range(-1, 1), 0, 2), 60)
	if not _free(sus, sus.lane, 42, 0): sus.lane = _pick_lane(sus, sus.lane, 60)
	if wanted.dodge > 0 and gap < 14 and gap > 4 and fmod(time, wanted.dodge) < dt: sus.lane = _pick_lane(sus, 0 if me.x > sus.x else 2, 40)
	if not _free(sus, sus.lane, 15, 0): goal = 30
	fright -= dt; if fright > 0: goal += wanted.flee
	if wanted.nervous and fmod(time, 7.0) < 0.9: goal = minf(goal, 25.0)
	if gap < -4: goal = max(goal, me.v + 9) # never lets itself drop behind
	goal = power.suspect_goal(goal)
	sus.v += clampf(goal - sus.v, -13 * dt, 10 * dt); var old := sus.vx
	var tv: float = clampf((Highway.LANES[sus.lane] - sus.x) * 1.9, -8, 8)
	if _lunging(gap, dt): tv = signf(me.x - sus.x) * 9.0
	sus.vx = lerpf(sus.vx, tv, 1 - exp(-3.2 * dt)); sus.x += sus.vx * dt; sus.s += sus.v * dt
	sus.steer = clampf((sus.vx - old) / max(dt, 0.001) * 0.035, -1, 1); sus.yaw = lerpf(sus.yaw, sus.vx / max(sus.v, 10) * 1.9 + sus.steer * 0.05, 1 - exp(-7 * dt)); _keep_in(sus)

func _lunging(gap: float, dt: float) -> bool:  # the worst suspects swing into a police car that comes alongside
	calm -= dt; lunge -= dt
	if wanted.ram and calm <= 0 and absf(gap) < 4.5 and absf(me.x - sus.x) < 4.6 and rules.over == "": lunge = 0.7; calm = 3.2
	return lunge > 0

func _traffic(dt: float):
	# when cars fill all three lanes ahead, they make way for the siren: our lane speeds up and the others drop back
	var full := {}
	for o in traffic: if o.dir > 0 and o.s > me.s - 4 and o.s < me.s + 45: full[o.lane] = true
	var jam := full.size() == 3
	for c in traffic:
		c.settle(dt)
		if c.dir > 0:
			var goal := c.cruise
			if jam and absf(c.s - me.s - 20) < 45: goal += 8.0 if absf(c.x - me.x) < 2 else -5.0
			for o in traffic: if o != c and o.dir > 0 and absf(o.x - c.x) < 2 and o.s > c.s and o.s - c.s < 20: goal = min(goal, o.v - 2)
			var stop := 5.0
			for o in [me, sus] + power.cars():  # brake for a slow or stopped chase car ahead
				var room: float = o.s - c.s - o.box.y - c.box.y - 2.0
				if o.v < c.v and absf(o.x - c.x) < 2.1 and o.s > c.s and room < pow(c.v - o.v, 2) / 14.0 + 3.0: goal = min(goal, maxf(0.0, o.v - 1.0)); stop = 10.0
			c.v = move_toward(c.v, goal, stop * dt); var tv := clampf((Highway.LANES[c.lane] - c.x) * 0.9, -2.2, 2.2); c.vx = lerpf(c.vx, tv, 1 - exp(-2.2 * dt)); c.x += c.vx * dt; c.yaw = c.vx / max(c.v, 8) * 1.2; c.s += c.v * dt; _keep_in(c)
			if c.s < me.s - 60 or c.s > me.s + 620: _respawn(c, me.s + rng.randf_range(380, 480))
		else:
			c.s -= c.v * dt
			if c.s < me.s - 40: _respawn(c, me.s + rng.randf_range(440, 560))

func _keep_in(c: Car):  # the other cars slide along the barriers
	var into := Contact.wall(c)
	if into != 0.0: c.x -= into; c.vx = minf(c.vx, 0.0) if into > 0 else maxf(c.vx, 0.0)

func _speed(c: Car) -> Vector2: return Vector2(sin(phi), cos(phi)) * me.v if c == me else Vector2(c.vx, c.v)  # across, along
func _shove(c: Car, to: Vector2, turn: float):  # a hit changes a car's speed and direction, and swings it round a little
	if c == me:
		me.v = maxf(to.length() if to.y > 0 else 0.0, 0.0); phi = clampf(atan2(to.x, maxf(to.y, 1.0)), -0.5, 0.5)
	else: c.vx = clampf(to.x, -7, 7); c.v = maxf(to.y, 0.0)
	c.twist = clampf(c.twist + turn * 0.6, -3.2, 3.2)
func _meet(a: Car, b: Car) -> float:  # keeps two cars apart and passes the blow between them; returns how hard they met
	var hit := Contact.touch(a, b)
	if hit.is_empty(): return -1.0
	var r := Contact.knock(a, b, hit, _speed(a), _speed(b)); Contact.part(a, b, hit)
	if r.closing > 0.0:
		if not a.loose: _shove(a, r.va, r.ta)
		if not b.loose: _shove(b, r.vb, r.tb)
	return r.closing

func _collide(_dt: float):
	var unit: Array = power.cars(); _let_go(); var hit := Contact.touch(me, sus)
	if not hit.is_empty() and not busted and power.pit_hit(): _let_go(); Contact.part(me, sus, hit)  # a PIT: slide.gd has the suspect's car now
	else:
		var f := _meet(me, sus)
		if f > 0.4 and not busted and hit_cd <= 0:
			hit_cd = 0.5; gfx.crash(me, sus, clampf(f * 0.06, 0.15, 1))
			if lunge > 0: lunge = 0.0; rules.rammed(); _bang(0.5 + f * 0.05, 2)
			else: fright = 2.5; rules.blow(f); _hurt(0.09 + clampf(f * 0.012, 0, 0.16), 0.5 + f * 0.05, true, wanted.harm)
	for k in traffic.size():
		var c := traffic[k]
		if c.dir < 0: continue
		for a in [me, sus] + unit:
			var hard := _meet(a, c)
			if a == me and hard > 0.6 and hit_cd <= 0: hit_cd = 0.4; rules.hit(hard); _bang(clampf(0.25 + hard * 0.05, 0, 0.9), 1); gfx.crash(me, c, clampf(hard * 0.06, 0.1, 0.7)); _pop_cap(c, rng.randi_range(0, 3))
		for q in range(k + 1, traffic.size()): if traffic[q].dir > 0: _meet(c, traffic[q])
	# parting two cars may have pushed one into a third, or into a barrier: settle the whole group
	var all: Array = [me, sus] + unit + traffic.filter(func(c): return c.dir > 0)
	for pass_ in 6:
		var clear := true
		for i in all.size():
			for j in range(i + 1, all.size()):
				var over := Contact.touch(all[i], all[j])
				if not over.is_empty(): Contact.part(all[i], all[j], over); clear = false
		if clear: break
	for c in all: c.x -= Contact.wall(c)
func _let_go():  # while the suspect slides after a PIT, slide.gd moves it and keeps it off the barriers; a wreck at rest cannot be pushed
	sus.loose = power.slide != null or power.wrecked; sus.mass = 1e6 if power.wrecked and power.slide == null else wanted.mass

func soft() -> float: return (1.0 + wanted.harm) / 2.0   # power-ups wear down a tough suspect better than ramming does
func _hurt(d: float, f: float, cap := true, harm := soft()):  # damages the suspect's car by d (1 = wrecked) with a hit of force f; cap = a hubcap may fly off
	damage += d * harm; _bang(f, 2); sus.mat.set_shader_parameter("hurt", clampf(damage, 0, 1))
	if cap: _pop_cap(sus, rng.randi_range(0, 3))
	if damage >= 1.0 and not busted: busted = true; bust_t = 0; _say("SUSPECT STOPPED", 4.0)
func _bang(f: float, n: int):
	if demo: print("t=%.1f hit damage=%.2f" % [time, damage])
	shake = min(1.2, shake + f); me.bounce_v += 0.6; audio.bang(f, n)
func _pop_cap(c: Car, w: int):  # a hubcap flies off, as it should
	if not c.hubs[w].visible: return
	c.hubs[w].visible = false; var m := MeshInstance3D.new(); m.mesh = c.hubs[w].mesh; m.material_override = Car.hub_mat; add_child(m); var side := 1.0 if w % 2 else -1.0
	caps.append({n = m, s = c.s, x = c.x + side, h = 0.4, v = c.v * 0.9, vx = side * rng.randf_range(1, 3), vh = rng.randf_range(2, 4.5), t = 0.0, r = 0.0})

func _fx(dt: float):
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
