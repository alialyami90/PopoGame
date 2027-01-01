class_name Powerups extends Node3D
## The player's power-ups in a chase: PIT maneuver, police car backup, helicopter, spikes.
## main.gd owns one of these as `power` and calls move(), tick(), suspect(), suspect_goal(), pace(), pit_hit(), cars() and hit().
## Everything keeps its place in road coordinates, so the road can be rebased at any time.

const KIT := {  # wait = seconds before it can be used again, harm = share of the suspect's car it takes off per hit
	# ends = a PIT finishes the chase when the suspect's car has this much left or less
	pit = {label = "PIT", wait = 16.0, harm = 0.15, lasts = 9.0, ends = 0.10},
	backup = {label = "BACKUP", wait = 30.0, harm = 0.09, hits = 3, lasts = 24.0},
	helicopter = {label = "AIR", wait = 30.0, harm = 0.08, shots = 4, lasts = 22.0},
	spikes = {label = "SPIKES", wait = 25.0, harm = 0.20, ahead = 150.0}}
const KEYS := {KEY_1: "pit", KEY_2: "backup", KEY_3: "helicopter", KEY_4: "spikes"}
const STRIP_X := 8.2; const STRIP_W := 13.9; const PIECES := 26   # the spikes slide out from the right shoulder to the median
const HOVER := 4.3; const ABOVE_BRIDGES := 12.5; const LEAD := 7.5   # the helicopter flies this far ahead of the suspect

var g; var buttons: Buttons
var cool := {}                                 # id -> seconds left before it is ready
var armed := 0.0; var marks: Node3D            # PIT: seconds left to make the hit
var slide: Slide; var wrecked := false; var slow_t := 0.0; var lean := Vector2.ZERO; var wheel := 0.0   # the suspect out of control
var unit: Car; var unit_st := {}               # backup car
var heli: Node3D; var heli_st := {}; var heli_parts := {}
var strip: MultiMeshInstance3D; var strip_car: Car; var strip_st := {}
var flat := false; var flat_t := 0.0; var was_busted := false
var loop: AudioStreamPlayer; var shots := {}

static func unlocked(id: String) -> bool: return Profile.has(id)   # bought in the menu

var kept := []
func setup(game):
	g = game
	for id in KIT: cool[id] = 0.0
	buttons = Buttons.new(); buttons.p = self; buttons.set_anchors_preset(Control.PRESET_FULL_RECT); buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.hud.add_child(buttons)
	_make_marks(); _make_strip()
	if Profile.has("backup") or Profile.has("spikes"): for f in ["police.glb", "police_albedo.png", "police_mrm.png"]: kept.append(load("res://models/" + f))   # their clean patrol car is not the player's model, so have it ready before it is called
	for n in ["helicopter", "tyre_burst", "radio", "rifle"]:  # a missing recording is simply silent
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
func ready_for(id: String) -> bool: return unlocked(id) and cool[id] <= 0 and not busy(id) and not g.busted and not wrecked
func busy(id: String) -> bool:
	match id:
		"pit": return armed > 0 or slide != null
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

func move(dt: float):  # before the collisions, so the backup car touches the others like any car
	if unit and g.hud.visible: _unit(dt)
func tick(dt: float):
	if not g.hud.visible: return
	for id in cool: if not busy(id): cool[id] = maxf(0.0, cool[id] - dt)
	if slow_t > 0:  # slow_t counts real seconds
		slow_t -= dt / Engine.time_scale; Engine.time_scale = 0.5 if slow_t > 0 else 1.0
	if was_busted and not g.busted: _fresh_suspect()
	was_busted = g.busted
	_pit(dt)
	if unit: unit.place(g.road, dt); _flash(unit, 0.37)
	if heli: _heli(dt)
	if not strip_st.is_empty(): _strip(dt)
	_flat(dt); _slide_look(dt)
	for c in [unit, strip_car]: if c: g.gfx.guest(c.mat, c.s, c.x)

# ---------------------------------------------------------------- hooks into main.gd
func cars() -> Array: return [unit] if unit else []      # extra cars that can run into traffic
func pace(acc: float) -> float:                          # adjusts the player's acceleration
	var gap: float = g.sus.s - g.me.s
	if slide: return minf(acc, clampf((minf(gap - (12.0 if wrecked else 9.0), 40) * 0.6 + g.sus.v - g.me.v) * 2.2, -16, 9))   # stay behind while it slides
	if flat and flat_t < 2.5 and gap > 5 and gap < 40: return minf(acc, ((gap - 9) * 0.6 + g.sus.v - g.me.v) * 2.2)  # ease off instead of shooting past
	if armed > 0 and not g.braking and gap > -6:            # close in fast, then hold the nose beside the suspect's rear wheel
		return clampf(((gap - 4.3) * 0.7 + g.sus.v - g.me.v) * 2.2, -14, acc + 5.0)
	return acc
func suspect_goal(goal: float) -> float:                 # adjusts the speed the suspect is aiming for
	if g.sus.s - g.me.s < -4: return goal
	if flat: goal -= 6.0 + 12.0 * clampf(1.0 - flat_t / 4.0, 0, 1)
	if heli and heli_st.phase != "leave": goal -= 3.0
	return goal
func suspect(dt: float) -> bool:                         # true while the suspect is out of control and not driving
	var c: Car = g.sus
	if wrecked and slide == null:                        # at rest: stay as it stopped until main.gd sends a new suspect
		if g.bust_t > 9: wrecked = false; return false
		g.bust_t += dt; return true
	if slide == null: return false
	slide.step(c, dt)
	if absf(c.x - g.me.x) < 1.0 + lerpf(1.0, c.half, absf(sin(c.yaw))):   # its tail or nose swings through here
		g.me.s = minf(g.me.s, c.s - lerpf(4.2, g.me.half + lerpf(1.0, c.half, absf(cos(c.yaw))), clampf(slide.t / 0.35, 0, 1)))
	if slide.wall > 2.0: g._bang(slide.wall * 0.08, 1); g.gfx.scrape(c, signf(c.x - 1.0)); g.gfx.debris(c, Vector3(0, 0.6, 0), 6, true)
	if slide.done:
		for k in 4: g.gfx.skid_last.erase("s%d" % k)
		slide = null
		if wrecked: g.busted = true; g.bust_t = 0.0; g._say("SUSPECT STOPPED", 4.0)
		else: c.yaw = 0.0; c.lane = clampi(roundi((c.x + 3.7) / 3.7), 0, 2)
	return true

# ---------------------------------------------------------------- PIT maneuver
func pit_hit() -> bool:
	## The cars are touching. Turns it into a PIT when it is armed and the player has a rear corner, not the middle of the bumper.
	## True means this contact does no ordinary damage.
	if slide or wrecked: return true
	var off: float = g.sus.x - g.me.x
	if armed <= 0 or g.me.s > g.sus.s - 1.0 or absf(off) < 0.45: return false
	armed = 0.0; slide = Slide.new(); slide.side = signf(off); wrecked = g.damage >= 1.0 - KIT.pit.ends - 0.001; slide.beaten = wrecked; wheel = g.sus.spin
	g.hit_cd = 0.9; g.phi += slide.side * 0.03; g.me.yaw += slide.side * 0.07; g.me.v = maxf(10.0, minf(g.me.v, g.sus.v + 1.0))
	g._hurt(minf(KIT.pit.harm, maxf(0.0, 0.95 - g.damage) / g.wanted.harm), 0.6); g.gfx.crash(g.me, g.sus, 0.35); g.snd.chirp2.volume_db = -2.0; g.snd.chirp2.play()
	if wrecked: g.damage = 1.0; slow_t = 0.7; g.sus.mat.set_shader_parameter("hurt", 1.0)
	g._say("PIT!", 1.4); return true
func _slide_look(dt: float):  # lean, wheels, smoke and tyre marks of a car that is sliding
	var c: Car = g.sus; var to := Vector2(slide.ay * 0.0085, slide.ax * 0.005) if slide else Vector2.ZERO
	lean = lean.lerp(to, 1 - exp(-7 * dt))
	if slide == null and not wrecked: return
	c.roll = lean.x; c.pitch = lean.y; c.body.transform.basis = Basis.from_euler(Vector3(c.pitch, 0, c.roll))
	var along := c.v * cos(c.yaw) + c.vx * sin(c.yaw); var held := slide == null or (slide.beaten and slide.t > 0.45)
	if not held: wheel = fmod(wheel + along / Car.SPEC[c.kind][2] * dt, TAU)
	c.spin = wheel; for w in c.wheels: w.rotation.x = -wheel
	if slide == null: return
	for k in 4:
		var at := Vector3(-0.84 if k % 2 else 0.84, 0.0, -Car.SPEC[c.kind][0 if k < 2 else 1]); var s: float = slide.skid[0 if k < 2 else 1]; var tag := "s%d" % k
		if s > 0.25: g.gfx.skid(tag, c, at, 0.25 + 0.5 * s)
		else: g.gfx.skid_last.erase(tag)
		if randf() < dt * 24 * s: g.gfx.puff(c, at + Vector3.UP * 0.15, Color(0.93, 0.92, 0.90, 0.25 + 0.35 * s), 1.3, 1.5, 0.0, 0.8)
	if wrecked:  # traffic behind stops instead of driving through
		for o in g.traffic: if o.dir > 0 and o.s < g.me.s - 4 and o.s > g.me.s - 75: o.v = move_toward(o.v, 0.0 if g.me.s - o.s < 20 + o.v else 14.0, 17 * dt)
func _pit(dt: float):
	marks.visible = armed > 0 and not g.busted
	if armed <= 0: return
	armed -= dt; var gap: float = g.sus.s - g.me.s
	if g.busted or wrecked: armed = 0.0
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
	marks = Node3D.new(); marks.add_child(mi); marks.position.z = g.sus.box.y - 2.71; marks.visible = false; g.sus.add_child(marks)

# ---------------------------------------------------------------- police car backup
func _flash(c: Car, offset: float):  # same rhythm as the player's light bar, out of step with it
	var f := fmod(g.time * 2.1 + offset, 1.0); var dark: float = g.gfx.L.dark; var k := 0.55 + 0.45 * dark
	var r := 1.0 if (f < 0.12 or (f > 0.2 and f < 0.34)) else 0.0; var b := 1.0 if (f > 0.5 and f < 0.62) or (f > 0.7 and f < 0.84) else 0.0
	c.bar[0].emission_energy_multiplier = r * 14.0; c.bar[1].emission_energy_multiplier = b * 14.0; c.glow("red", r * k); c.glow("blue", b * k); c.lights(dark, c.v < c.last_v - 0.05)
func _call_unit():
	unit = Car.make("police"); unit.lane = 0 if g.me.x > 0 else 2; unit.x = Highway.LANES[unit.lane]; unit.s = maxf(5.0, g.me.s - 32); unit.v = g.me.v + 14; unit.last_v = unit.v
	g.add_child(unit); unit.place(g.road, 0.016); unit_st = {phase = "come", t = 0.0, all = 0.0, hits = 0, side = 1.0}
func _unit(dt: float):
	var u := unit; var st := unit_st; var sus: Car = g.sus; var me: Car = g.me; st.t += dt; st.all += dt
	var gap: float = sus.s - u.s; var tx := u.x; var goal: float = sus.v; var quick := 3.0
	if st.phase != "leave" and (g.busted or wrecked or st.all > KIT.backup.lasts): st.phase = "leave"; st.t = 0.0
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
				if absf(gap) < 1.8 and absf(u.x - tx) < 0.9 and slide == null: st.phase = "slam"; st.t = 0.0
			if not g._free(u, u.lane, 12, 0) and gap > 14: goal = minf(goal, 30)
		"slam":
			goal = sus.v + clampf(gap * 3, -8, 8); tx = sus.x; quick = 5.5
			if absf(u.x - sus.x) < Contact.reach(u, Vector2.RIGHT) + Contact.reach(sus, Vector2.RIGHT) + 0.1:
				st.hits += 1; st.phase = "off"; st.t = 0.0; sus.vx -= st.side * 6.5; u.vx = st.side * 5.5; u.twist = -st.side * 0.6; u.bounce_v += 0.5
				g._hurt(KIT.backup.harm, 0.35)
		"off":
			goal = sus.v + clampf(gap * 3, -8, 8); tx = sus.x + st.side * 3.0
			if st.hits >= KIT.backup.hits: st.phase = "leave"; st.t = 0.0
			elif st.t > 0.85 and slide == null: st.phase = "slam"; st.t = 0.0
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
	u.steer = clampf((u.vx - old) / maxf(dt, 0.001) * 0.03, -1, 1); u.yaw = lerpf(u.yaw, u.vx / maxf(u.v, 10) * 1.7, 1 - exp(-8 * dt)); u.settle(dt)
	for o in [sus, me]:  # it gives way to both, so the cars touch but never overlap
		var touch := Contact.touch(u, o)
		if not touch.is_empty(): u.x -= touch.n.x * touch.depth; u.s -= touch.n.y * touch.depth

# ---------------------------------------------------------------- helicopter
func ready_helicopter(): if heli_parts.is_empty(): _make_heli(); heli_parts.node.visible = false; heli_parts.beam.visible = false   # loaded before the chase, because it is big
func _call_heli():
	ready_helicopter()
	heli = heli_parts.node; heli.visible = true; if shots.has("helicopter"): shots.helicopter.play()
	heli_st = {phase = "come", t = 0.0, all = 0.0, fired = 0, hits = 0, flash = 0.0, s = maxf(5.0, g.me.s - 30), x = clampf(g.me.x + 2.0, -1.5, 5.0), h = 15.0, yaw = 0.0, v = g.me.v + 16, vx = 0.0, vh = 0.0, pitch = -0.2, roll = 0.0}
func _make_heli():
	var src: Node3D = load("res://models/helicopter.glb").instantiate(); var n := Node3D.new(); var tilt := Node3D.new(); n.add_child(tilt); g.add_child(n)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/car.gdshader"); mat.set_shader_parameter("albedo_tex", load("res://models/helicopter_albedo.png")); mat.set_shader_parameter("mrm_tex", load("res://models/helicopter_mrm.png"))
	var blade := StandardMaterial3D.new(); blade.albedo_color = Color(0.05, 0.05, 0.05); blade.roughness = 0.5
	var lamp := StandardMaterial3D.new(); lamp.albedo_color = Color(0.8, 0.78, 0.7); lamp.emission_enabled = true; lamp.emission = Color(1, 0.94, 0.8)
	var beacon := StandardMaterial3D.new(); beacon.albedo_color = Color(0.5, 0.03, 0.02); beacon.emission_enabled = true; beacon.emission = Color(1, 0.06, 0.04)
	var part := func(name: String, m: Material, to: Node3D) -> MeshInstance3D: var i := MeshInstance3D.new(); i.mesh = src.find_child(name).mesh; i.material_override = m; to.add_child(i); return i
	var cloth := StandardMaterial3D.new(); cloth.albedo_color = Color(0.035, 0.045, 0.075); cloth.roughness = 0.9
	var skin := StandardMaterial3D.new(); skin.albedo_color = Color(0.50, 0.32, 0.22); skin.roughness = 0.7
	part.call("legs", cloth, tilt); var gunner := Node3D.new(); gunner.position = Vector3(0.66, 0.80, 0.16); tilt.add_child(gunner)   # sits in the open door on the right
	part.call("gunner_cloth", cloth, gunner); part.call("gunner_skin", skin, gunner); part.call("gunner_black", blade, gunner)
	part.call("body", mat, tilt); part.call("lamp", lamp, tilt); part.call("beacon", beacon, tilt)
	var rotor: MeshInstance3D = part.call("rotor", blade, tilt); rotor.position = Vector3(0, 2.62, 0.05)
	var hub := Node3D.new(); hub.position = Vector3(-0.26, 1.73, 4.33); hub.rotation.z = PI / 2; tilt.add_child(hub); var tail: MeshInstance3D = part.call("tail_rotor", blade, hub)
	var blur := ShaderMaterial.new(); blur.shader = load("res://shaders/rotor.gdshader")
	for d in [[tilt, rotor.position, 7.9], [hub, Vector3.ZERO, 1.3]]:
		var pm := PlaneMesh.new(); pm.size = Vector2.ONE * d[2]; var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = blur; mi.position = d[1]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d[0].add_child(mi)
	var glow := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * 2.2; glow.mesh = qm; glow.position = Vector3(0, 2.34, 0.75); glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := StandardMaterial3D.new(); gm.albedo_texture = load("res://textures/glow.png"); gm.albedo_color = Color(1, 0.08, 0.05); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; gm.disable_fog = true; glow.material_override = gm; tilt.add_child(glow)
	var beam := SpotLight3D.new(); beam.position = Vector3(-0.3, 0.28, -1.2); beam.spot_range = 26; beam.spot_angle = 17; beam.spot_attenuation = 0.6; beam.light_color = Color(1, 0.95, 0.84); n.add_child(beam)
	var flash := MeshInstance3D.new(); var fq := QuadMesh.new(); fq.size = Vector2.ONE * 1.5; flash.mesh = fq; flash.position = Vector3(0.05, 0.47, -1.42); flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; flash.visible = false; gunner.add_child(flash)
	var fm: StandardMaterial3D = gm.duplicate(); fm.albedo_color = Color(5.0, 3.6, 1.8); flash.material_override = fm
	var tracer := MeshInstance3D.new(); var tb := BoxMesh.new(); tb.size = Vector3(0.055, 0.055, 1.0); tracer.mesh = tb; tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tracer.visible = false; tracer.top_level = true; n.add_child(tracer)
	var tm := StandardMaterial3D.new(); tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.albedo_color = Color(4.0, 2.7, 1.0, 0.9); tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.disable_fog = true; tracer.material_override = tm
	src.free(); heli_parts = {mat = mat, gunner = gunner, flash = flash, tracer = tracer, node = n, tilt = tilt, rotor = rotor, tail = tail, lamp = lamp, beacon = beacon, glow = glow, beam = beam}
func _bridge_near(s: float) -> bool:  # anything across the road that the helicopter has to climb over
	for k in range(int(maxf(0, s - 14) / Highway.CHUNK), int((s + 72) / Highway.CHUNK) + 1):
		for o in [[Highway.has_gantry(k), 30.0], [Highway.has_overpass(k), 24.0]]: if o[0] and k * Highway.CHUNK + o[1] > s - 14 and k * Highway.CHUNK + o[1] < s + 72: return true
	return false
func _heli(dt: float):
	## Flies ahead of the suspect with its open door turned back, while the sniper fires. The first shot is a near miss.
	var st := heli_st; var sus: Car = g.sus; st.t += dt; st.all += dt; var gap: float = sus.s + LEAD - st.s; var tx: float = clampf(sus.x * 0.5 + 1.8, -0.5, 4.6); var want := HOVER; var climb := 9.0; var face := 0.0
	if st.phase != "leave" and (g.busted or wrecked or st.all > KIT.helicopter.lasts): st.phase = "leave"; st.t = 0.0
	var goal: float = sus.v + clampf(gap * 1.3, -14, 28); var blocked := _bridge_near(st.s)
	match st.phase:
		"come": if absf(gap) < 5.0 and not blocked: st.phase = "aim"; st.t = 0.0
		"aim":
			face = 1.12
			var ready: bool = not blocked and absf(gap) < 4.0 and st.h < HOVER + 1.6 and st.yaw > 0.95
			if not ready: st.t = minf(st.t, 0.55)
			elif st.t > (1.15 if st.fired else 1.3): _shoot(st); st.t = 0.0
			if st.fired >= KIT.helicopter.shots and st.t > 0.5: st.phase = "leave"; st.t = 0.0
		"leave":
			want = 60.0; goal = sus.v + 16.0; climb = 11.0; tx = 5.0
			if st.t > 5.5:
				heli.visible = false; heli = null; heli_parts.beam.visible = false; heli_parts.flash.visible = false; heli_parts.tracer.visible = false
				if shots.has("helicopter"): shots.helicopter.stop()
				return
	if blocked: want = maxf(want, ABOVE_BRIDGES)
	st.vh = lerpf(st.vh, clampf((want - st.h) * 3.0, -climb * 0.8, climb), 1 - exp(-5 * dt)); st.h += st.vh * dt
	var dv := clampf(goal - st.v, -22 * dt, 22 * dt); st.v += dv; st.s += st.v * dt; st.yaw = lerpf(st.yaw, face, 1 - exp(-2.6 * dt))
	st.vx = lerpf(st.vx, clampf((tx - st.x) * 2.4, -6, 6), 1 - exp(-4 * dt)); st.x += st.vx * dt
	# it leans the way it flies, which is half sideways while the door faces back
	var nose := -0.12 - clampf(dv / maxf(dt, 0.001) * 0.012, -0.22, 0.22); var bank: float = -st.vx * 0.04
	st.pitch = lerpf(st.pitch, nose * cos(st.yaw) + bank * sin(st.yaw), 1 - exp(-4 * dt)); st.roll = lerpf(st.roll, bank * cos(st.yaw) - nose * sin(st.yaw) + 0.02 * sin(st.all * 2.3), 1 - exp(-4 * dt))
	if shots.has("helicopter"): shots.helicopter.volume_db = -5.0 - 0.28 * Vector2(st.s - g.me.s, st.h).length()   # fades with distance
	heli.transform = g.road.frame(st.s, st.x, st.h + 0.05 * sin(st.all * 3.1), st.yaw); heli_parts.tilt.rotation = Vector3(st.pitch, 0, st.roll); g.gfx.guest(heli_parts.mat, st.s, st.x)
	heli_parts.rotor.rotation.y = fmod(st.all * 31.0, TAU); heli_parts.tail.rotation.y = fmod(st.all * 53.0, TAU)
	var gunner: Node3D = heli_parts.gunner
	if st.phase == "aim": gunner.look_at(sus.global_transform * Vector3(0, 0.9, -1.0)); gunner.rotate_object_local(Vector3.RIGHT, 0.12 * exp(-st.t * 9.0) if st.fired else 0.0)   # kicks up with each shot
	else: gunner.rotation = Vector3(0, -PI / 2, 0)
	st.flash -= dt; heli_parts.flash.visible = st.flash > 0.0; heli_parts.tracer.visible = st.flash > 0.0
	if st.flash > 0.0: _aim_tracer(st)
	var dark: float = g.gfx.L.dark; var on := fmod(st.all, 0.9) < 0.12; heli_parts.beacon.emission_energy_multiplier = 9.0 if on else 0.2; heli_parts.glow.visible = on; heli_parts.lamp.emission_energy_multiplier = 0.3 + 6.0 * dark
	var beam: SpotLight3D = heli_parts.beam; beam.visible = dark > 0.3; beam.light_energy = 30.0 * dark
	if beam.visible: beam.look_at(sus.global_position + Vector3.UP * 0.4)
func _aim_tracer(st: Dictionary):  # both ends move, so it is laid again on every frame it shows
	var to: Vector3 = g.sus.global_transform * st.mark; var from: Vector3 = heli_parts.flash.global_position
	heli_parts.tracer.global_transform = Transform3D(Basis.looking_at(to - from) * Basis.from_scale(Vector3(1, 1, from.distance_to(to))), (from + to) * 0.5)
func _shoot(st: Dictionary):
	var sus: Car = g.sus; st.fired += 1; st.flash = 0.11; var miss: bool = st.fired == 1
	var local := Vector3(1.9, 0.05, -2.6) if miss else Vector3([0.35, -0.3, 0.1][st.fired % 3], 0.93, [-1.9, -1.5, -2.1][st.fired % 3])   # beside the car, then into the bonnet
	st.mark = local
	if shots.has("rifle"): shots.rifle.pitch_scale = g.rng.randf_range(0.95, 1.05)
	_play("rifle"); g.gfx.spark(sus, local, Vector3(0, 0.9, 0.5), 10 if miss else 22, 0.8)
	g.gfx.puff(sus, local, Color(0.72, 0.66, 0.56, 0.55) if miss else Color(0.45, 0.44, 0.43, 0.5), 0.9, 1.1 if miss else 0.9, 0.25 if miss else 0.8, 1.6)
	sus.vx += g.rng.randf_range(2.0, 3.5) * (-1.0 if miss or sus.x > 1.5 else 1.0)   # the driver flinches
	if miss: return
	st.hits += 1; sus.v = maxf(14.0, sus.v - 2.5); sus.bounce_v -= 0.7; g._hurt(KIT.helicopter.harm, 0.15, false)

# ---------------------------------------------------------------- spikes
func _make_strip():  # one 0.53 m piece, repeated across the road. Pieces still behind the shoulder are not drawn
	var steel := Highway.Mb.new(); var tip := Highway.Mb.new(); var w := STRIP_W / PIECES
	for q in [-1.0, 1.0]: steel.box(Transform3D(Basis(Vector3.UP, q * 0.86), Vector3(0, 0.035 + 0.012 * q, 0)), Vector3(0.96, 0.04, 0.11), Color(0.13, 0.13, 0.14) if q > 0 else Color(0.95, 0.66, 0.10))
	for z in [-0.34, 0.0, 0.34]:
		var c := Vector3(0.0 if z == 0.0 else w * 0.5 - 0.05, 0.04, z); var r := 0.07; var top := c + Vector3(0, 0.26, 0)
		for e in 4: var a := Vector3(r, 0, 0).rotated(Vector3.UP, e * PI / 2); var b := Vector3(r, 0, 0).rotated(Vector3.UP, (e + 1) * PI / 2); tip.quad(c + a, c + b, top, top, (a + b).normalized(), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.82, 0.82, 0.80), Color(1, 1, 1))
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.35; m.metallic = 0.3; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var am := ArrayMesh.new(); steel.commit(am, m); tip.commit(am, m); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = am; mm.instance_count = PIECES
	for k in PIECES: mm.set_instance_transform(k, Transform3D(Basis(), Vector3(-STRIP_W + (k + 0.5) * w, 0, 0)))   # the far end first
	strip = MultiMeshInstance3D.new(); strip.multimesh = mm; strip.visible = false; strip.extra_cull_margin = 2.0; g.add_child(strip)
func _lay_strip():
	strip_st = {phase = "wait", t = 0.0, s = g.sus.s + KIT.spikes.ahead, off = STRIP_W}   # off = how far it still is pulled back to the right
	strip_car = Car.make("police"); strip_car.s = strip_st.s + 7.0; strip_car.x = Highway.EDGE + 2.1; g.add_child(strip_car)   # parked behind the barrier
func _strip(dt: float):
	var st := strip_st; var sus: Car = g.sus; st.t += dt
	match st.phase:
		"wait": if sus.s > st.s - 95 or g.me.s > st.s - 95: st.phase = "out"; st.t = 0.0
		"out":
			st.off = STRIP_W * pow(1.0 - clampf(st.t / 0.6, 0, 1), 2)
			for c in g.traffic: if c.dir > 0 and absf(c.s + 1.5 - st.s) < c.v * dt + 0.1: c.twist = 0.8; c.v *= 0.8
			if not flat and sus.s + 1.5 >= st.s and sus.s - st.s < 20 and not g.busted and not wrecked: _burst()
			if sus.s - 2.5 >= st.s: st.phase = "back"; st.t = 0.0
		"back": st.off = STRIP_W * pow(clampf((st.t - 0.15) / 0.8, 0, 1), 2)   # dragged off the road by its rope, in one piece
	var shown := clampi(ceili((STRIP_W - st.off) / STRIP_W * PIECES), 0, PIECES); strip.visible = shown > 0; strip.multimesh.visible_instance_count = shown
	strip.transform = g.road.frame(st.s, STRIP_X + st.off, 0.03)
	strip_car.place(g.road, dt); _flash(strip_car, 0.61)
	if st.s < g.me.s - 30: strip_car.queue_free(); strip_car = null; strip.visible = false; strip_st = {}
func _burst():  # the tyres are pierced and go down over a second or so; nothing flies off
	flat = true; flat_t = 0.0; var c: Car = g.sus; c.bounce_v = 1.0; c.v = maxf(14.0, c.v - 2); c.vx += g.rng.randf_range(-2, 2)
	g._hurt(KIT.spikes.harm, 0.2, false); _play("tyre_burst")
	if not g.busted: g._say("TYRES BLOWN", 1.8)
func _flat(dt: float):
	if not flat: return
	flat_t += dt; var c: Car = g.sus; var down := smoothstep(0.0, 1.3, flat_t); c.position.y -= 0.075 * down
	for w in c.wheels: w.get_child(0).scale = Vector3(1.0 + 0.12 * down, 1.0 - 0.21 * down, 1.0 - 0.21 * down)
	if flat_t < 1.0 and randf() < dt * 30: g.gfx.puff(c, Vector3([-0.95, 0.95].pick_random(), 0.15, [-Car.SPEC[c.kind][0], -Car.SPEC[c.kind][1]].pick_random()), Color(0.85, 0.84, 0.82, 0.22), 0.5, 0.6, 0.7, 0.3)   # air rushing out
	if down >= 1.0 and c.v > 12 and randf() < dt * 7: g.gfx.spark(c, Vector3([-0.88, 0.88].pick_random(), 0.06, [-Car.SPEC[c.kind][0], -Car.SPEC[c.kind][1]].pick_random()), Vector3(0, 0.15, 0.8), 3, 0.5)   # a rim touches now and then
	if not g.busted and slide == null: c.vx += (sin(g.time * 4.3) + 0.6 * sin(g.time * 7.1)) * 6.0 * dt
func _fresh_suspect():
	flat = false; armed = 0.0; slide = null; wrecked = false
	for w in g.sus.wheels: w.get_child(0).scale = Vector3.ONE
	for h in g.sus.hubs: h.visible = true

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
			if ok or busy or p.cool[id] <= 0: _icon(id, ink)   # dimmed while there is nobody to use it on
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
