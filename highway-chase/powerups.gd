class_name Powerups extends Node3D
## The player's power-ups in a chase: PIT maneuver, police car backup, helicopter, spikes.
## main.gd owns one of these as `power` and calls tick(), suspect(), suspect_goal(), pace(), pit_hit(), cars() and hit().
## Everything keeps its place in road coordinates, so the road can be rebased at any time.

const KIT := {  # wait = seconds before it can be used again, harm = share of the suspect's car it takes off per hit
	pit = {label = "PIT", wait = 16.0, harm = 0.30, lasts = 9.0},
	backup = {label = "BACKUP", wait = 30.0, harm = 0.09, hits = 3, lasts = 24.0},
	helicopter = {label = "AIR", wait = 30.0, harm = 0.08, hits = 3, lasts = 20.0},
	spikes = {label = "SPIKES", wait = 25.0, harm = 0.20, ahead = 150.0}}
const KEYS := {KEY_1: "pit", KEY_2: "backup", KEY_3: "helicopter", KEY_4: "spikes"}
const STRIP_X := 8.2; const STRIP_W := 13.9   # the spikes unfold from the right shoulder to the median
const HOVER := 5.2; const ABOVE_BRIDGES := 12.5; const ROOF := 1.22

var g; var buttons: Buttons
var cool := {}                                 # id -> seconds left before it is ready
var armed := 0.0; var marks: Node3D            # PIT: seconds left to make the hit
var spin_t := 0.0; var spin_from := 0.0; var spin_dir := 1.0; var slow_t := 0.0
var unit: Car; var unit_st := {}               # backup car
var heli: Node3D; var heli_st := {}; var heli_parts := {}
var strip: MeshInstance3D; var strip_car: Car; var strip_st := {}
var flat := false; var flat_t := 0.0; var rim_sparks: CPUParticles3D; var was_busted := false
var loop: AudioStreamPlayer; var shots := {}

static func unlocked(_id: String) -> bool: return true  # how power-ups are earned is not decided; the menu's Profile.has(id) goes here

func setup(game):
	g = game
	for id in KIT: cool[id] = 0.0
	buttons = Buttons.new(); buttons.p = self; buttons.set_anchors_preset(Control.PRESET_FULL_RECT); buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.hud.add_child(buttons)
	_make_marks(); _make_strip(); _make_sparks()
	for n in ["helicopter", "tyre_burst", "radio"]:  # a missing recording is simply silent
		for ext in ["ogg", "wav"]:
			var path := "res://sounds/%s.%s" % [n, ext]
			if shots.has(n) or not ResourceLoader.exists(path): continue
			var a := AudioStreamPlayer.new(); a.stream = load(path); a.bus = "World"; add_child(a); shots[n] = a
			if n == "helicopter" and a.stream is AudioStreamWAV: a.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD; a.stream.loop_end = int(a.stream.get_length() * a.stream.mix_rate)
func _exit_tree(): Engine.time_scale = 1.0

# ---------------------------------------------------------------- using them
func hit(at: Vector2) -> bool:
	## Called with every new touch. True when the touch was on a button, so the steering can ignore it.
	if not g.hud.visible or g.clean: return false
	var id := buttons.at(at)
	if id != "": use(id)
	return id != ""
func _unhandled_key_input(e: InputEvent):
	if g and g.hud.visible and e.pressed and not e.echo and KEYS.has(e.physical_keycode): use(KEYS[e.physical_keycode])
func ready_for(id: String) -> bool: return unlocked(id) and cool[id] <= 0 and not busy(id) and not g.busted
func busy(id: String) -> bool:
	match id:
		"pit": return armed > 0 or spin_t > 0
		"backup": return unit != null
		"helicopter": return heli != null
		_: return not strip_st.is_empty()
func use(id: String) -> bool:
	if not ready_for(id): return false
	cool[id] = KIT[id].wait; buttons.press(id)
	match id:
		"pit": armed = KIT.pit.lasts; g._say("CLIP A REAR CORNER", 2.2)
		"backup": _call_unit(); g._say("BACKUP ON THE WAY", 2.0); _play("radio")
		"helicopter": _call_heli(); g._say("AIR UNIT INBOUND", 2.0); _play("radio")
		"spikes": _lay_strip(); g._say("SPIKES AHEAD", 2.0); _play("radio")
	return true
func _play(n: String): if shots.has(n): shots[n].play()

func tick(dt: float):
	if not g.hud.visible: return
	for id in cool: if not busy(id): cool[id] = maxf(0.0, cool[id] - dt)
	if slow_t > 0:  # slow_t counts real seconds
		slow_t -= dt / Engine.time_scale; Engine.time_scale = 0.35 if slow_t > 0 else 1.0
	if was_busted and not g.busted: _fresh_suspect()
	was_busted = g.busted
	_pit(dt)
	if unit: _unit(dt)
	if heli: _heli(dt)
	if not strip_st.is_empty(): _strip(dt)
	_flat(dt)

# ---------------------------------------------------------------- hooks into main.gd
func cars() -> Array: return [unit] if unit else []      # extra cars that can run into traffic
func pace(acc: float) -> float:                          # adjusts the player's acceleration
	var gap: float = g.sus.s - g.me.s
	if spin_t > 0: return clampf((minf(gap - 10, 40) * 0.6 + g.sus.v - g.me.v) * 2.2, -16, 6)   # hold station while it spins
	if flat and flat_t < 2.5 and gap > 5 and gap < 40: return minf(acc, ((gap - 9) * 0.6 + g.sus.v - g.me.v) * 2.2)  # ease off instead of shooting past
	if armed > 0 and not g.braking and gap > -6:            # close in fast, then hold the nose beside the suspect's rear wheel
		return clampf(((gap - 4.3) * 0.7 + g.sus.v - g.me.v) * 2.2, -14, acc + 5.0)
	return acc
func suspect_goal(goal: float) -> float:                 # adjusts the speed the suspect is aiming for
	if g.sus.s - g.me.s < -4: return goal
	if flat: goal -= 6.0 + 12.0 * clampf(1.0 - flat_t / 4.0, 0, 1)
	if heli and heli_st.phase != "leave": goal -= 3.0
	return goal
func suspect(dt: float) -> bool:                         # true while the suspect is spinning and not driving
	if spin_t <= 0: return false
	spin_t = maxf(0.0, spin_t - dt); var c: Car = g.sus; var f := 1.0 - spin_t / 1.7; var e := 1.0 - pow(1.0 - f, 2.2)
	c.yaw = lerpf(spin_from, spin_dir * TAU, e); c.steer = -spin_dir * 0.8 * (1 - f); c.v = move_toward(c.v, 22.0, 15 * dt)
	c.vx *= exp(-1.6 * dt); c.x = clampf(c.x + c.vx * dt, -5.6, 7.3); c.s += c.v * dt
	g.me.s = minf(g.me.s, c.s - lerpf(4.3, 5.5, minf(f * 4, 1)))                                 # its tail swings through here
	for q in [-0.84, 0.84]: if randf() < dt * 30: g._emit(c, Vector3(q, 0.1, 1.4), Color(0.88, 0.86, 0.82, 0.5), 0.9, 1.3)
	if spin_t <= 0: c.yaw = 0.0
	return true

# ---------------------------------------------------------------- PIT maneuver
func pit_hit() -> bool:
	## The cars are touching. Turns it into a PIT when it is armed and the player has a rear corner, not the middle of the bumper.
	var off: float = g.sus.x - g.me.x
	if armed <= 0 or spin_t > 0 or g.me.s > g.sus.s - 1.0 or absf(off) < 0.45: return false
	var side := signf(off); armed = 0.0; spin_t = 1.7; spin_from = g.sus.yaw; spin_dir = -side; slow_t = 0.55
	g.sus.vx = side * 5.0
	g.phi += side * 0.05; g.me.v = maxf(10.0, g.me.v - 5.0); g.me.s = minf(g.me.s, g.sus.s - 4.6); g.hit_cd = 0.9
	g._hurt(KIT.pit.harm, 0.9); g.snd.chirp2.volume_db = -2.0; g.snd.chirp2.play()
	if not g.busted: g._say("PIT!", 1.4)
	return true
func _pit(dt: float):
	marks.visible = armed > 0 and not g.busted
	if armed <= 0: return
	armed -= dt; var gap: float = g.sus.s - g.me.s
	if g.busted: armed = 0.0
	elif armed <= 0: cool.pit *= 0.5                     # missed: half the wait
	marks.scale = Vector3.ONE * (1.0 + 0.10 * sin(g.time * 11.0))
	if gap > 0 and gap < 22 and absf(g.input_steer) < 0.35:   # a gentle pull towards the nearer rear corner
		var to: float = g.sus.x + (1.2 if g.me.x >= g.sus.x else -1.2); g.me.x += clampf(to - g.me.x, -1, 1) * 2.2 * dt
func _make_marks():  # amber brackets on the road that hug the suspect's two rear corners
	var mb := Highway.Mb.new()
	for q in [-1.0, 1.0]:
		for bar in [[Vector3(q * 1.50, 0, 2.35), Vector3(0.26, 0.02, 1.9)], [Vector3(q * 1.10, 0, 3.43), Vector3(1.06, 0.02, 0.26)]]: mb.box(Transform3D(Basis(), bar[0]), bar[1])
	var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.68, 0.16); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.disable_fog = true
	var am := ArrayMesh.new(); mb.commit(am, m); var mi := MeshInstance3D.new(); mi.mesh = am; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.position.y = 0.09
	marks = Node3D.new(); marks.add_child(mi); marks.visible = false; g.sus.add_child(marks)

# ---------------------------------------------------------------- police car backup
func _flash(c: Car, offset: float):  # same rhythm as the player's light bar, out of step with it
	var f := fmod(g.time * 2.1 + offset, 1.0); var dark: float = g.LOOKS[g.look].dark; var k := 0.55 + 0.45 * dark
	var r := 1.0 if (f < 0.12 or (f > 0.2 and f < 0.34)) else 0.0; var b := 1.0 if (f > 0.5 and f < 0.62) or (f > 0.7 and f < 0.84) else 0.0
	c.bar[0].emission_energy_multiplier = r * 3.5; c.bar[1].emission_energy_multiplier = b * 3.5; c.glow("red", r * k); c.glow("blue", b * k); c.lights(dark, c.v < c.last_v - 0.05)
func _call_unit():
	unit = Car.make("police"); unit.lane = 0 if g.me.x > 0 else 2; unit.x = Highway.LANES[unit.lane]; unit.s = maxf(5.0, g.me.s - 32); unit.v = g.me.v + 14; unit.last_v = unit.v
	g.add_child(unit); unit.place(g.road, 0.016); unit_st = {phase = "come", t = 0.0, all = 0.0, hits = 0, side = 1.0}
func _unit(dt: float):
	var u := unit; var st := unit_st; var sus: Car = g.sus; var me: Car = g.me; st.t += dt; st.all += dt
	var gap: float = sus.s - u.s; var tx := u.x; var goal: float = sus.v; var quick := 3.0
	if st.phase != "leave" and (g.busted or st.all > KIT.backup.lasts): st.phase = "leave"; st.t = 0.0
	match st.phase:
		"come":
			goal = sus.v + clampf(gap * 0.7 + 2.5 * signf(gap), -8, 20)
			if gap > 14:
				if fmod(st.all, 0.4) < dt: u.lane = g._pick_lane(u, sus.lane, 45)
				if me.s > u.s - 4 and me.s - u.s < 26 and absf(Highway.LANES[u.lane] - me.x) < 2.4: u.lane = 0 if me.x > 0 else 2   # go round the player
				tx = Highway.LANES[u.lane]; st.side = -1.0 if sus.x > 0 else 1.0
			else:
				if sus.x * st.side > 4.6: st.side = -st.side     # no room between the suspect and the barrier
				tx = sus.x + st.side * 2.8
				if absf(gap) < 1.8 and absf(u.x - tx) < 0.9 and spin_t <= 0: st.phase = "slam"; st.t = 0.0
			if not g._free(u, u.lane, 12, 0) and gap > 14: goal = minf(goal, 30)
		"slam":
			goal = sus.v + clampf(gap * 3, -8, 8); tx = sus.x; quick = 5.5
			if absf(u.x - sus.x) < 2.0:
				st.hits += 1; st.phase = "off"; st.t = 0.0; sus.vx -= st.side * 6.5; u.vx = st.side * 5.5; u.wobble = -st.side * 0.06; u.bounce_v += 0.5
				g._hurt(KIT.backup.harm, 0.35)
		"off":
			goal = sus.v + clampf(gap * 3, -8, 8); tx = sus.x + st.side * 3.0
			if st.hits >= KIT.backup.hits: st.phase = "leave"; st.t = 0.0
			elif st.t > 0.85 and spin_t <= 0: st.phase = "slam"; st.t = 0.0
		"leave":  # drops back past the player on the emptier side
			goal = minf(sus.v, me.v) - 13.0; tx = -4.2 if me.x > 0.9 else 6.2
			if u.s < me.s - 24: u.queue_free(); unit = null; return
	u.v = maxf(4.0, u.v + clampf(goal - u.v, -14 * dt, 15 * dt)); var old := u.vx
	u.vx = lerpf(u.vx, clampf((tx - u.x) * 3.0, -quick * 2, quick * 2), 1 - exp(-(5.0 if st.phase == "slam" else 3.2) * dt)); u.x = clampf(u.x + u.vx * dt, -5.7, 7.5); u.s += u.v * dt
	if absf(u.x - sus.x) < 1.9 and u.s < sus.s and sus.s - u.s < 5.6: u.s = sus.s - 5.6; u.v = minf(u.v, sus.v)     # never drives through the suspect
	if absf(u.x - me.x) < 1.95 and absf(u.s - me.s) < 5.6:                                                            # nor through the player
		if absf(u.x - me.x) > 1.0: var push := signf(u.x - me.x); u.x = me.x + push * 1.95; u.vx = maxf(0.0, u.vx * push) * push
		elif u.s < me.s: u.s = me.s - 5.6; u.v = minf(u.v, me.v)
		else: u.x = clampf(u.x + signf(u.x - me.x + 0.001) * 6 * dt, -5.7, 7.5)
	u.steer = clampf((u.vx - old) / maxf(dt, 0.001) * 0.03, -1, 1); u.yaw = lerpf(u.yaw, u.vx / maxf(u.v, 10) * 1.7, 1 - exp(-8 * dt)); u.wobble = lerpf(u.wobble, 0, dt * 3)
	u.place(g.road, dt); _flash(u, 0.37)

# ---------------------------------------------------------------- helicopter
func _call_heli():
	if heli_parts.is_empty(): _make_heli()
	heli = heli_parts.node; heli.visible = true; if shots.has("helicopter"): shots.helicopter.play()
	heli_st = {phase = "come", t = 0.0, all = 0.0, hits = 0, s = maxf(5.0, g.me.s - 30), x = clampf(g.me.x + 2.0, -2.8, 7.0), h = 15.0, v = g.me.v + 16, vx = 0.0, vh = 0.0, pitch = -0.2, roll = 0.0}
func _make_heli():
	var src: Node3D = load("res://models/helicopter.glb").instantiate(); var n := Node3D.new(); var tilt := Node3D.new(); n.add_child(tilt); g.add_child(n)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/car.gdshader"); mat.set_shader_parameter("albedo_tex", load("res://models/helicopter_albedo.png")); mat.set_shader_parameter("mrm_tex", load("res://models/helicopter_mrm.png"))
	var blade := StandardMaterial3D.new(); blade.albedo_color = Color(0.05, 0.05, 0.05); blade.roughness = 0.5
	var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color(0.8, 0.78, 0.7); lamp.emission_enabled = true; lamp.emission = Color(1, 0.94, 0.8)
	var beacon := StandardMaterial3D.new(); beacon.albedo_color = Color(0.5, 0.03, 0.02); beacon.emission_enabled = true; beacon.emission = Color(1, 0.06, 0.04)
	var part := func(name: String, m: Material, to: Node3D) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = src.find_child(name).mesh; i.material_override = m; to.add_child(i); return i
	part.call("body", mat, tilt); part.call("lamp", lamp, tilt); part.call("beacon", beacon, tilt)
	var rotor: MeshInstance3D = part.call("rotor", blade, tilt); rotor.position = Vector3(0, 2.62, 0.05)
	var hub := Node3D.new(); hub.position = Vector3(-0.26, 1.73, 4.33); hub.rotation.z = PI / 2; tilt.add_child(hub); var tail: MeshInstance3D = part.call("tail_rotor", blade, hub)
	var blur := ShaderMaterial.new(); blur.shader = load("res://shaders/rotor.gdshader")
	for d in [[tilt, rotor.position, 7.9], [hub, Vector3.ZERO, 1.3]]:
		var pm := PlaneMesh.new(); pm.size = Vector2.ONE * d[2]; var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = blur; mi.position = d[1]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d[0].add_child(mi)
	var glow := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * 2.2; glow.mesh = qm; glow.position = Vector3(0, 2.34, 0.75); glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := StandardMaterial3D.new(); gm.albedo_texture = load("res://textures/glow.png"); gm.albedo_color = Color(1, 0.08, 0.05); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; gm.disable_fog = true; glow.material_override = gm; tilt.add_child(glow)
	var beam := SpotLight3D.new(); beam.position = Vector3(-0.3, 0.28, -1.2); beam.spot_range = 26; beam.spot_angle = 17; beam.spot_attenuation = 0.6; beam.light_color = Color(1, 0.95, 0.84); n.add_child(beam)
	src.free(); heli_parts = {node = n, tilt = tilt, rotor = rotor, tail = tail, lamp = lamp, beacon = beacon, glow = glow, beam = beam}
func _bridge_near(s: float) -> bool:  # anything across the road that the helicopter has to climb over
	for k in range(int(maxf(0, s - 14) / Highway.CHUNK), int((s + 72) / Highway.CHUNK) + 1):
		for o in [[Highway.has_gantry(k), 30.0], [Highway.has_overpass(k), 24.0]]: if o[0] and k * Highway.CHUNK + o[1] > s - 14 and k * Highway.CHUNK + o[1] < s + 72: return true
	return false
func _heli(dt: float):
	var st := heli_st; var sus: Car = g.sus; st.t += dt; st.all += dt; var gap: float = sus.s - st.s; var tx: float = clampf(sus.x, -3.4, 7.0); var want := HOVER; var climb := 9.0
	if st.phase != "leave" and ((g.busted and st.t > 0.6) or st.all > KIT.helicopter.lasts): st.phase = "leave"; st.t = 0.0
	var goal: float = sus.v + clampf(gap * 1.3, -14, 28); var blocked := _bridge_near(st.s)
	match st.phase:
		"come": if absf(gap) < 2.0 and absf(tx - st.x) < 0.9 and not blocked and st.h < HOVER + 1.5: st.phase = "dive"; st.t = 0.0
		"dive":
			want = ROOF - 0.6; goal = sus.v + clampf(gap * 4, -12, 12)
			if blocked: st.phase = "come"
			elif st.h < ROOF + 0.03 and absf(gap) < 1.4 and absf(st.x - sus.x) < 0.95:
				st.hits += 1; st.phase = "up"; st.t = 0.0; st.vh = 7.0; sus.bounce_v = -2.6; sus.v = maxf(12.0, sus.v - 5.0); sus.vx += g.rng.randf_range(-3.5, 3.5); st.roll += g.rng.randf_range(-0.12, 0.12)
				g._hurt(KIT.helicopter.harm, 0.35)
		"up":
			if st.hits >= KIT.helicopter.hits and st.t > 0.5: st.phase = "leave"; st.t = 0.0
			elif st.hits < KIT.helicopter.hits and st.t > 1.1 and not blocked: st.phase = "dive"; st.t = 0.0
		"leave":
			want = 60.0; goal = sus.v + 16.0; climb = 11.0; tx = 6.0
			if st.t > 5.5:
				heli.visible = false; heli = null; heli_parts.beam.visible = false
				if shots.has("helicopter"): shots.helicopter.stop()
				return
	if blocked: want = maxf(want, ABOVE_BRIDGES)
	if st.phase != "up" or st.t > 0.25 or blocked: st.vh = lerpf(st.vh, clampf((want - st.h) * 3.0, -climb * 0.8, climb), 1 - exp(-5 * dt))
	st.h = maxf(ROOF - 0.05, st.h + st.vh * dt); var dv := clampf(goal - st.v, -22 * dt, 22 * dt); st.v += dv; st.s += st.v * dt
	st.vx = lerpf(st.vx, clampf((tx - st.x) * 3.4, -9, 9), 1 - exp(-5 * dt)); st.x += st.vx * dt
	st.pitch = lerpf(st.pitch, -0.10 - clampf(dv / maxf(dt, 0.001) * 0.012, -0.22, 0.22), 1 - exp(-4 * dt)); st.roll = lerpf(st.roll, -st.vx * 0.045 + 0.025 * sin(st.all * 2.3), 1 - exp(-4 * dt))
	if shots.has("helicopter"): shots.helicopter.volume_db = -5.0 - 0.28 * Vector2(st.s - g.me.s, st.h).length()   # fades with distance
	heli.transform = g.road.frame(st.s, st.x, st.h + 0.05 * sin(st.all * 3.1)); heli_parts.tilt.rotation = Vector3(st.pitch * smoothstep(1.0, 4.0, st.h), 0, st.roll)
	heli_parts.rotor.rotation.y = fmod(st.all * 31.0, TAU); heli_parts.tail.rotation.y = fmod(st.all * 53.0, TAU)
	var dark: float = g.LOOKS[g.look].dark; var on := fmod(st.all, 0.9) < 0.12; heli_parts.beacon.emission_energy_multiplier = 4.0 if on else 0.2; heli_parts.glow.visible = on; heli_parts.lamp.emission_energy_multiplier = 0.3 + 3.5 * dark
	var beam: SpotLight3D = heli_parts.beam; beam.visible = dark > 0.3 and st.h > 2.2; beam.light_energy = 14.0 * dark
	if beam.visible: beam.look_at(g.sus.global_position + Vector3.UP * 0.4, Vector3.FORWARD if absf(gap) < 0.5 else Vector3.UP)
	if st.h < 4.0 and randf() < dt * 22: g._emit(sus, Vector3(g.rng.randf_range(-2.4, 2.4), 0.05, g.rng.randf_range(-2.5, 2.5)), Color(0.72, 0.64, 0.52, 0.28), 0.9, 1.9)  # dust from the downwash

# ---------------------------------------------------------------- spikes
func _make_strip():
	var steel := Highway.Mb.new(); var tip := Highway.Mb.new(); var n := 26; var w := STRIP_W / n
	for k in n:  # folding lattice, with a row of spikes on each edge
		for q in [-1.0, 1.0]: steel.box(Transform3D(Basis(Vector3.UP, q * 0.86), Vector3(-(k + 0.5) * w, 0.035 + 0.012 * q, 0)), Vector3(0.96, 0.04, 0.11), Color(0.13, 0.13, 0.14) if q > 0 else Color(0.95, 0.66, 0.10))
		for z in [-0.34, 0.0, 0.34]:
			var c := Vector3(-(k + (0.5 if z == 0.0 else 0.0)) * w - 0.05, 0.04, z); var r := 0.07; var top := c + Vector3(0, 0.26, 0)
			for e in 4: var a := Vector3(r, 0, 0).rotated(Vector3.UP, e * PI / 2); var b := Vector3(r, 0, 0).rotated(Vector3.UP, (e + 1) * PI / 2); tip.quad(c + a, c + b, top, top, (a + b).normalized(), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.82, 0.82, 0.80), Color(1, 1, 1))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.35; m.metallic = 0.3; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var am := ArrayMesh.new(); steel.commit(am, m); tip.commit(am, m); strip = MeshInstance3D.new(); strip.mesh = am; strip.visible = false; strip.extra_cull_margin = 2.0; g.add_child(strip)
func _lay_strip():
	strip_st = {phase = "wait", t = 0.0, s = g.sus.s + KIT.spikes.ahead, open = 0.0}
	strip_car = Car.make("police"); strip_car.s = strip_st.s + 7.0; strip_car.x = Highway.EDGE + 2.1; g.add_child(strip_car)   # parked behind the barrier
func _strip(dt: float):
	var st := strip_st; var sus: Car = g.sus; st.t += dt
	match st.phase:
		"wait": if sus.s > st.s - 95 or g.me.s > st.s - 95: st.phase = "out"; st.t = 0.0
		"out":
			st.open = 1.0 - pow(1.0 - clampf(st.t / 0.45, 0, 1), 3)
			if sus.s + 1.5 >= st.s: st.phase = "pull"; st.t = 0.0; if not g.busted and sus.s - st.s < 20: _burst()
			for c in g.traffic: if c.dir > 0 and absf(c.s + 1.5 - st.s) < c.v * dt + 0.1: c.wobble = 0.22; c.v *= 0.75; g._pop_cap(c, 0)
		"pull": st.open = 1.0 - smoothstep(0.10, 0.34, st.t)   # whipped away before the player arrives
	strip.visible = st.open > 0.02; var f: Transform3D = g.road.frame(st.s, STRIP_X, 0.03); strip.transform = f.scaled_local(Vector3(maxf(0.03, st.open), 1, 1))
	strip_car.place(g.road, dt); _flash(strip_car, 0.61)
	if st.s < g.me.s - 30: strip_car.queue_free(); strip_car = null; strip.visible = false; strip_st = {}
func _burst():
	flat = true; flat_t = 0.0; var c: Car = g.sus; c.bounce_v = 2.0; c.v = maxf(14.0, c.v - 4); c.vx += g.rng.randf_range(-4, 4)
	for k in 4: g._pop_cap(c, k)
	for w in c.wheels: w.get_child(0).visible = false; w.get_child(1).visible = true    # down to the rims
	for k in 8:  # strips of rubber
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.10, 0.03, g.rng.randf_range(0.25, 0.6)); m.mesh = b; m.material_override = Car.tyre_mat; g.add_child(m); var side := 1.0 if k % 2 else -1.0
		g.caps.append({n = m, s = c.s + (1.5 if k < 4 else -1.3), x = c.x + side * 0.9, h = 0.3, v = c.v * g.rng.randf_range(0.6, 0.95), vx = side * g.rng.randf_range(0.5, 4), vh = g.rng.randf_range(2, 6), t = 0.0, r = g.rng.randf() * TAU})
	for q in [-0.85, 0.85]: for z in [-1.5, 1.3]: for k in 2: g._emit(c, Vector3(q, 0.25, z), Color(0.8, 0.78, 0.74, 0.6), 0.7, 1.4)
	g._hurt(KIT.spikes.harm, 0.45); _play("tyre_burst")
	if not g.busted: g._say("TYRES BLOWN", 1.8)
func _flat(dt: float):
	rim_sparks.emitting = flat and g.sus.v > 9
	if not flat: return
	flat_t += dt; g.sus.position.y -= 0.12                                   # sits lower without tyres
	if not g.busted and spin_t <= 0: g.sus.vx += (sin(g.time * 4.3) + 0.6 * sin(g.time * 7.1)) * 7.0 * dt
func _fresh_suspect():
	flat = false; armed = 0.0
	for w in g.sus.wheels: w.get_child(0).visible = true
	for h in g.sus.hubs: h.visible = true
func _make_sparks():
	rim_sparks = CPUParticles3D.new(); rim_sparks.emitting = false; rim_sparks.amount = 36; rim_sparks.lifetime = 0.32; rim_sparks.local_coords = false; rim_sparks.direction = Vector3(0, 0.45, 1); rim_sparks.spread = 22; rim_sparks.initial_velocity_min = 4; rim_sparks.initial_velocity_max = 12
	rim_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS; rim_sparks.emission_points = PackedVector3Array([Vector3(-0.85, 0.15, 1.4), Vector3(0.85, 0.15, 1.4), Vector3(-0.85, 0.15, -1.4), Vector3(0.85, 0.15, -1.4)])
	var b := BoxMesh.new(); b.size = Vector3(0.03, 0.03, 0.34); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(1, 0.74, 0.34); b.material = m; rim_sparks.mesh = b; g.sus.add_child(rim_sparks)

# ---------------------------------------------------------------- buttons
class Buttons extends Control:
	## One column for the steering thumb, 45% to 75% down the screen. Set `left` for a left-handed layout.
	const CREAM := Color(0.95, 0.91, 0.80); const INK := Color(0.08, 0.07, 0.06, 0.62); const AMBER := Color(0.93, 0.62, 0.20); const R := 42.0
	var p: Powerups; var left := false; var pressed := {}; var bold: Font = load("res://fonts/BarlowCondensed-Bold.ttf")
	func _process(_d): queue_redraw()
	func ids() -> Array: return p.KIT.keys().filter(func(id): return Powerups.unlocked(id))
	func centre(k: int) -> Vector2: return Vector2(18 + R if left else size.x - 18 - R, size.y * (0.45 + 0.30 * (k + 0.5) / 4.0))
	func at(pos: Vector2) -> String:
		var l := ids(); var reach := size.y * 0.30 / 8.0
		for k in l.size(): if absf(pos.y - centre(k).y) <= reach and absf(pos.x - centre(k).x) < R + 18: return l[k]
		return ""
	func press(id: String): pressed[id] = Time.get_ticks_msec()
	func _draw():
		if p == null or p.g.clean: return
		var l := ids()
		for k in l.size():
			var id: String = l[k]; var c := centre(k); var ok := p.ready_for(id); var busy := p.busy(id); var since: float = (Time.get_ticks_msec() - pressed.get(id, -9999)) / 1000.0; var pop := 1.0 - 0.10 * exp(-since * 9.0)
			var ink := CREAM if ok else Color(CREAM, 0.42); var wait: float = p.KIT[id].wait
			draw_set_transform(c, 0, Vector2.ONE * pop); draw_circle(Vector2(0, 2), R, Color(0, 0, 0, 0.25), true, -1, true); draw_circle(Vector2.ZERO, R, AMBER if busy else INK, true, -1, true)
			if busy: ink = Color(0.10, 0.08, 0.06)
			if ok: draw_arc(Vector2.ZERO, R - 2, 0, TAU, 48, Color(CREAM, 0.85), 3.0, true)
			elif not busy: draw_arc(Vector2.ZERO, R - 2, 0, TAU, 48, Color(CREAM, 0.16), 3.0, true); draw_arc(Vector2.ZERO, R - 2, -PI / 2, -PI / 2 + TAU * (1.0 - p.cool[id] / wait), 48, Color(CREAM, 0.7), 3.0, true)
			elif id == "pit" and p.armed > 0: draw_arc(Vector2.ZERO, R - 3, -PI / 2, -PI / 2 + TAU * p.armed / p.KIT.pit.lasts, 48, Color(0.10, 0.08, 0.06), 4.0, true)
			if ok or busy: _icon(id, ink)
			else: _text("%d" % ceili(p.cool[id]), Vector2(0, 7), 36, Color(CREAM, 0.85))
			if not OS.has_feature("mobile"): draw_string(bold, Vector2(R + 2 if left else -R - 24, 9), str(p.KIT.keys().find(id) + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 26, Color(CREAM, 0.75))   # its key on a PC
			_text(p.KIT[id].label, Vector2(0, 30), 19, ink if busy or ok else Color(CREAM, 0.7))
		draw_set_transform(Vector2.ZERO)
	func _text(t: String, at_p: Vector2, s: int, c: Color): draw_string(bold, at_p + Vector2(-R, 0), t, HORIZONTAL_ALIGNMENT_CENTER, R * 2, s, c)
	func _poly(pts: Array, c: Color, t := Transform2D.IDENTITY):
		var a := PackedVector2Array(); for q in pts: a.append(t * q)
		draw_colored_polygon(a, c); a.append(a[0]); draw_polyline(a, c, 1.2, true)
	func _icon(id: String, c: Color):
		var V := func(l: Array) -> Array: return range(l.size() / 2).map(func(k): return Vector2(l[k * 2], l[k * 2 + 1]))
		match id:
			"pit":  # from above: one car nudges the other's rear corner round
				var car: Array = V.call([-6, -12, -4, -15, 4, -15, 6, -12, 6, 12, 4.5, 14, -4.5, 14, -6, 12]); var front: Array = V.call([-4.2, -7, 4.2, -7, 3.4, -2.5, -3.4, -2.5]); var back: Array = V.call([-3.4, 6, 3.4, 6, 4.2, 9, -4.2, 9]); var hole := Color(AMBER if c.v < 0.5 else INK, 1)
				for w in [Transform2D(0.12, Vector2.ONE * 0.84, 0, Vector2(-10, -5)), Transform2D(-1.05, Vector2.ONE * 0.84, 0, Vector2(6, -19))]: _poly(car, c, w); _poly(front, hole, w); _poly(back, hole, w)
				draw_arc(Vector2(5, -17), 19, 0.15, 1.15, 14, c, 2.8, true); _poly(V.call([18, -15, 29, -15, 23.5, -22]), c)
			"backup":  # patrol car from the front
				_poly(V.call([-10, -19, 10, -19, 15, -9, 20, -6, 20, 6, -20, 6, -20, -6, -15, -9]), c); _poly(V.call([-19, 6, -12, 6, -12, 11, -19, 11]), c); _poly(V.call([12, 6, 19, 6, 19, 11, 12, 11]), c); _poly(V.call([-8, -27, 8, -27, 8, -22, -8, -22]), c)
				var cut := Color(AMBER if c.v < 0.5 else INK, 1); _poly(V.call([-8, -16, 8, -16, 11.5, -9, -11.5, -9]), cut); for q in [-14.0, 14.0]: draw_circle(Vector2(q, -1), 3.2, cut, true, -1, true)
			"helicopter":  # side view
				_poly(V.call([-22, -9, -18, -15, -10, -18, 0, -18, 6, -13, 26, -14, 29, -21, 32, -21, 31, -9, 8, -7, 2, 0, -14, 0, -20, -4]), c); draw_line(Vector2(-28, -23), Vector2(18, -23), c, 2.5, true); draw_line(Vector2(-5, -23), Vector2(-5, -18), c, 2.5, true)
				draw_line(Vector2(-18, 7), Vector2(6, 7), c, 2.5, true); draw_line(Vector2(-12, 0), Vector2(-13, 7), c, 2.0, true); draw_line(Vector2(-1, 0), Vector2(0, 7), c, 2.0, true)
				_poly(V.call([-19, -9, -16, -13, -10, -15, -10, -8]), Color(AMBER if c.v < 0.5 else INK, 1))
			"spikes":
				for k in 4: var x := -21.0 + k * 14.0; _poly([Vector2(x - 5.5, 2), Vector2(x, -22 if k % 2 else -17), Vector2(x + 5.5, 2)], c)
				_poly(V.call([-28, 4, 28, 4, 28, 9, -28, 9]), c)
