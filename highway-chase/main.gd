extends Node3D
## Highway chase proof of concept: driving, suspect, traffic, camera, light and sound.

const LOOKS := [
	{name = "BLEACHED DAY", top = "5f88a6", mid = "a3b8be", hor = "d8d2c0", fog = "c9c5b6", sun = "fff0d8", sun_e = 1.3, sun_rot = Vector3(-34, 38, 0), amb = "b9bcb4", amb_e = 0.62, fog_b = 25.0, fog_e = 480.0, cloud = "ece5d2", cloud_a = 0.55, near = "a8a594", far = "b9b6a5", lit = 0.0, dark = 0.0, glow = 0.35, sat = 0.76, con = 1.16, sh = Vector3(0.018, 0.026, 0.030), hi = Vector3(1.015, 1.0, 0.955), road = "f4f5f6", stars = 0.0},
	{name = "GOLDEN HOUR", top = "5d6d85", mid = "c79d78", hor = "f0b573", fog = "d99f68", sun = "ffb266", sun_e = 1.5, sun_rot = Vector3(-15, 157, 0), amb = "8d8390", amb_e = 0.62, fog_b = 15.0, fog_e = 430.0, cloud = "d9a083", cloud_a = 0.7, near = "8a6a5c", far = "b08568", lit = 0.25, dark = 0.45, glow = 1.0, sat = 0.84, con = 1.08, sh = Vector3(0.030, 0.022, 0.034), hi = Vector3(1.04, 0.99, 0.90), road = "fff0e0", stars = 0.0},
	{name = "NIGHT SHIFT", top = "0b1420", mid = "16222e", hor = "4a3c35", fog = "2a2725", sun = "8fa6c4", sun_e = 0.26, sun_rot = Vector3(-46, 30, 0), amb = "4d5667", amb_e = 0.66, fog_b = 10.0, fog_e = 420.0, cloud = "3a342f", cloud_a = 0.55, near = "10151a", far = "1e2226", lit = 1.0, dark = 1.0, glow = 0.0, sat = 0.86, con = 1.06, sh = Vector3(0.010, 0.017, 0.028), hi = Vector3(1.03, 1.0, 0.94), road = "e6dccf", stars = 0.5}]

var road := Highway.new(); var me: Car; var sus: Car; var traffic: Array[Car] = []
var cam := Camera3D.new(); var env := Environment.new(); var sky_mat := ShaderMaterial.new(); var sun := DirectionalLight3D.new(); var grade := ShaderMaterial.new()
var police_l: Array[OmniLight3D] = []; var beam := SpotLight3D.new()
var look := 0; var retro := false; var clean := false; var demo := false
var time := 0.0; var damage := 0.0; var busted := false; var bust_t := 0.0; var msg := ""; var msg_t := 0.0; var hit_cd := 0.0
var input_steer := 0.0; var phi := 0.0; var sliding := false; var braking := false
var cam_x := 0.0; var cam_yaw := 0.0; var cam_back := 8.0; var shake := 0.0; var fov := 47.0
var touched := false; var steer_id := -1; var brake_id := -1; var steer_from := Vector2.ZERO; var steer_now := Vector2.ZERO
const GONE := Transform3D(Basis(Vector3.RIGHT * 0.001, Vector3.UP * 0.001, Vector3.BACK * 0.001), Vector3(0, -50, 0))
var puffs: MultiMesh; var puff := []; var puff_i := 0; var puff_t := 0.0; var sparks: CPUParticles3D; var skids: MultiMesh; var skid_i := 0; var caps := []
var snd := {}; var rng := RandomNumberGenerator.new(); var shots := []; var hud: Control; var power := Powerups.new()

func _ready():
	rng.seed = 7
	for a in OS.get_cmdline_user_args():
		if a == "demo": demo = true
		elif a == "clean": clean = true
		elif a == "retro": retro = true
		elif a.begins_with("look="): look = int(a.trim_prefix("look="))
		elif a.begins_with("shots="): for q in a.trim_prefix("shots=").split(","): shots.append(float(q))
	_fit_window(); add_child(road); road.setup(); _world()
	me = Car.make("police"); me.s = 110; me.x = 0; me.v = 34; add_child(me)
	sus = Car.make("suspect"); sus.s = 165; sus.x = 3.7; sus.v = 40; sus.lane = 2; add_child(sus)
	var kinds := ["sedan", "wagon", "pickup", "sedan", "truck", "wagon", "sedan", "pickup", "sedan", "truck", "wagon", "sedan", "sedan", "pickup"]
	for i in kinds.size():
		var c := Car.make(kinds[i], Car.PAINTS[(i * 5 + 1) % Car.PAINTS.size()] if kinds[i] != "truck" else ["d8ccb0", "b9c0b4"][i % 2]); c.dir = 1.0 if i < 8 else -1.0
		add_child(c); traffic.append(c); _respawn(c, me.s + 40 + i * 42 if i < 8 else me.s + 60 + (i - 8) * 75)
	_effects(); _sounds(); road.fill(me.s); set_look(look); _say("CATCH THE SUSPECT", 3.0)
	var layer := CanvasLayer.new(); layer.layer = 0; add_child(layer); var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.material = grade; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(r)
	var l2 := CanvasLayer.new(); l2.layer = 1; add_child(l2); hud = load("res://hud.gd").new(); hud.g = self; hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; l2.add_child(hud)
	add_child(power); power.setup(self)
	_camera(1.0)

func _fit_window():  # on a PC, a phone-shaped window as tall as the screen allows; --resolution still wins
	var w := get_window(); var base := Vector2i(540, 960)
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless" or w.size != base or not shots.is_empty(): return
	var room := DisplayServer.screen_get_usable_rect(w.current_screen); var tall := int(room.size.y * 0.92)
	w.size = Vector2i(tall * 9 / 16, tall); w.position = room.position + (room.size - w.size) / 2

func _world():
	sky_mat.shader = load("res://shaders/sky.gdshader"); sky_mat.set_shader_parameter("skyline", load("res://textures/skyline.png")); sky_mat.set_shader_parameter("clouds", load("res://textures/clouds.png"))
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128; env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_sky_affect = 0.0; env.fog_depth_curve = 0.85; env.fog_density = 1.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 85; sun.directional_shadow_split_1 = 0.18; sun.shadow_bias = 0.06; sun.shadow_blur = 1.6; sun.shadow_normal_bias = 1.5; add_child(sun)
	cam.far = 900; cam.near = 0.2; add_child(cam); cam.make_current(); grade.shader = load("res://shaders/grade.gdshader")

func set_look(i: int):
	look = posmod(i, LOOKS.size()); var L: Dictionary = LOOKS[look]
	for p in [["top", "top"], ["mid", "mid"], ["horizon", "hor"], ["sun_color", "sun"], ["cloud_color", "cloud"], ["city_near", "near"], ["city_far", "far"]]: sky_mat.set_shader_parameter(p[0], Color(L[p[1]]))
	sun.rotation_degrees = L.sun_rot; sun.light_color = Color(L.sun); sun.light_energy = L.sun_e
	sky_mat.set_shader_parameter("sun_dir", sun.basis.z); sky_mat.set_shader_parameter("sun_glow", L.glow); sky_mat.set_shader_parameter("cloud_amount", L.cloud_a); sky_mat.set_shader_parameter("city_lights", L.lit); sky_mat.set_shader_parameter("stars", L.stars)
	env.ambient_light_color = Color(L.amb); env.ambient_light_energy = L.amb_e; env.fog_light_color = Color(L.fog); env.fog_depth_begin = L.fog_b; env.fog_depth_end = L.fog_e; env.fog_light_energy = 1.0
	for p in [["saturation", "sat"], ["contrast", "con"], ["shadows", "sh"], ["highlights", "hi"]]: grade.set_shader_parameter(p[0], L[p[1]])
	grade.set_shader_parameter("retro", 1.0 if retro else 0.0)
	road.mats.road.albedo_color = Color(L.road); road.mats.building.emission_energy_multiplier = 1.1 * L.lit; road.mats.ads.emission_energy_multiplier = 0.55 * L.dark; road.mats.signs.emission_energy_multiplier = 0.35 * L.dark; road.mats.lamp.emission_energy_multiplier = 3.0 * L.dark
	road.set_night(L.dark > 0.8); beam.light_energy = 16.0 * L.dark; beam.visible = L.dark > 0.3

func _effects():
	for k in 2: var o := OmniLight3D.new(); o.light_color = [Color(1, 0.08, 0.05), Color(0.1, 0.25, 1)][k]; o.omni_range = 11; o.omni_attenuation = 1.3; o.position = Vector3([0.9, -0.9][k], 2.1, 0.3); me.add_child(o); police_l.append(o)
	beam.position = Vector3(0, 0.9, -2.9); beam.rotation_degrees = Vector3(-4, 0, 0); beam.spot_range = 60; beam.spot_angle = 30; beam.spot_attenuation = 0.9; beam.light_color = Color(1, 0.9, 0.72); me.add_child(beam)
	_make_puffs()
	sparks = CPUParticles3D.new(); sparks.emitting = false; sparks.amount = 26; sparks.lifetime = 0.35; sparks.local_coords = false; sparks.direction = Vector3(0, 0.5, 1); sparks.spread = 28; sparks.initial_velocity_min = 5; sparks.initial_velocity_max = 13; var bm := BoxMesh.new(); bm.size = Vector3(0.025, 0.025, 0.28); var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.albedo_color = Color(1, 0.75, 0.35); bm.material = sm; sparks.mesh = bm; sparks.particle_flag_align_y = false; me.add_child(sparks)
	skids = MultiMesh.new(); skids.transform_format = MultiMesh.TRANSFORM_3D; var q := PlaneMesh.new(); q.size = Vector2(0.2, 1.0); var km := StandardMaterial3D.new(); km.albedo_color = Color(0.03, 0.028, 0.026, 0.62); km.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; km.roughness = 1; q.material = km; skids.mesh = q; skids.instance_count = 260; _clear_skids()
	var mi := MultiMeshInstance3D.new(); mi.multimesh = skids; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000); add_child(mi)
func _make_puffs():  # one pool of soft smoke sprites shared by tyres and damaged engines
	puffs = MultiMesh.new(); puffs.transform_format = MultiMesh.TRANSFORM_3D; puffs.use_colors = true
	var q := QuadMesh.new(); q.size = Vector2.ONE; var m := StandardMaterial3D.new(); m.albedo_texture = load("res://textures/smoke.png"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; q.material = m
	puffs.mesh = q; puffs.instance_count = 90
	for k in 90: puff.append({t = 9.0, life = 1.0, p = Vector3.ZERO, v = Vector3.ZERO, c = Color.WHITE, z = 1.0}); puffs.set_instance_transform(k, GONE); puffs.set_instance_color(k, Color(1, 1, 1, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = puffs; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000); add_child(mi)
func _emit(c: Car, at_local: Vector3, col: Color, life: float, size: float):
	var tint: Color = Color.WHITE.lerp(Color(LOOKS[look].amb), LOOKS[look].dark * 0.85); var fwd := -c.basis.z
	puff[puff_i] = {t = 0.0, life = life, p = c.transform * at_local, v = fwd * c.v * 0.82 + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.5, 1.5), rng.randf_range(-1, 1)), c = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, col.a), z = size * rng.randf_range(0.8, 1.3)}; puff_i = (puff_i + 1) % puff.size()
func _move_puffs(dt: float):
	for k in puff.size():
		var q: Dictionary = puff[k]
		if q.t >= q.life: continue
		q.t += dt; q.p += q.v * dt; q.v *= exp(-1.1 * dt); var f: float = q.t / q.life; var s: float = q.z * (0.35 + 1.5 * sqrt(f))
		if f >= 1.0: puffs.set_instance_transform(k, GONE)
		else: puffs.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * s), q.p + Vector3.UP * s * 0.35)); puffs.set_instance_color(k, Color(q.c, q.c.a * (1 - f) * minf(1, f * 8)))
func _clear_skids(): for k in skids.instance_count: skids.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -50, 0)))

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
		if e.pressed and power.hit(e.position): return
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
		var moved := road.rebase(me.s); _clear_skids()
		for q in puff: q.p -= moved
	road.update(me.s)
	me.place(road, dt); sus.place(road, dt); for c in traffic: c.place(road, dt)
	power.tick(dt); _fx(dt); _camera(dt); _audio()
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
	acc = power.pace(acc)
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
		phi = -phi * 0.3; me.yaw = me.yaw * 0.3 - side * 0.02; me.v = max(8.0, me.v - 5 * dt - imp * 0.5); sparks.position = Vector3(side, 0.55, -1.8)
	sparks.emitting = scrape and me.v > 10; _vol("scrape", -12.0 if scrape and me.v > 10 else -60.0, dt)

func _suspect(dt: float):
	if power.suspect(dt): return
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
	goal = power.suspect_goal(goal)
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
	if not busted and absf(sus.s - me.s) < me.half + sus.half and absf(sus.x - me.x) < 1.95 and not power.pit_hit():
		var rel := absf(me.v - sus.v) + absf(sin(phi) * me.v - sus.vx) * 0.8; var side := signf(sus.x - me.x + 0.001); var behind := sus.s > me.s
		if absf(sus.x - me.x) > 1.5: sus.vx += side * 4.5; me.x -= side * 0.12; phi -= side * 0.02
		else: var m := me.v; me.v = min(me.v, sus.v) - 2.5; sus.v = max(sus.v, m) + (2.0 if behind else 0.0); me.s = sus.s - (me.half + sus.half + 0.05) * (1 if behind else -1); sus.vx += rng.randf_range(-4, 4)
		if hit_cd <= 0: hit_cd = 0.5; _hurt(0.09 + clampf(rel * 0.012, 0, 0.16), 0.5 + rel * 0.05)
	for c in traffic:
		if c.dir < 0: continue
		for a in [me, sus] + power.cars():
			if absf(c.s - a.s) < c.half + a.half and absf(c.x - a.x) < 1.95:
				var side := signf(c.x - a.x + 0.001)
				if absf(c.x - a.x) > 1.5: c.vx += side * 3; a.x -= side * 0.1
				elif a.s < c.s: var dv: float = a.v - c.v; c.v += max(0, dv) * 0.6; a.v = max(8.0, a.v - max(0, dv) * 0.55 - 1); a.s = c.s - c.half - a.half - 0.05; c.vx += side * 3.5; c.wobble = side * clampf(dv * 0.018, 0, 0.4)
				if a == me and hit_cd <= 0: hit_cd = 0.4; _bang(0.8, 1); _pop_cap(c, rng.randi_range(0, 3))

func _hurt(d: float, f: float):  # damages the suspect's car by d (1 = wrecked) with a hit of force f
	damage += d; _bang(f, 2); _pop_cap(sus, rng.randi_range(0, 3)); sus.mat.set_shader_parameter("hurt", clampf(damage, 0, 1))
	if damage >= 1.0 and not busted: busted = true; bust_t = 0; _say("SUSPECT STOPPED", 4.0)
func _bang(f: float, n: int):
	if demo: print("t=%.1f hit damage=%.2f" % [time, damage])
	shake = min(1.2, shake + f); me.bounce_v += 0.6; var p: AudioStreamPlayer = snd["hit%d" % n]; p.volume_db = -14 + 10 * clampf(f, 0, 1); p.pitch_scale = rng.randf_range(0.85, 1.15); p.play()
func _pop_cap(c: Car, w: int):  # a hubcap flies off, as it should
	if not c.hubs[w].visible: return
	c.hubs[w].visible = false; var m := MeshInstance3D.new(); m.mesh = c.hubs[w].mesh; m.material_override = Car.hub_mat; add_child(m); var side := 1.0 if w % 2 else -1.0
	caps.append({n = m, s = c.s, x = c.x + side, h = 0.4, v = c.v * 0.9, vx = side * rng.randf_range(1, 3), vh = rng.randf_range(2, 4.5), t = 0.0, r = 0.0})

func _fx(dt: float):
	var L: Dictionary = LOOKS[look]; var f := fmod(time * 2.1, 1.0); var pr := 1.0 if (f < 0.12 or (f > 0.2 and f < 0.34)) else 0.0; var pb := 1.0 if (f > 0.5 and f < 0.62) or (f > 0.7 and f < 0.84) else 0.0; var k: float = 0.55 + 0.45 * L.dark
	me.bar[0].emission_energy_multiplier = pr * 3.5; me.bar[1].emission_energy_multiplier = pb * 3.5; me.glow("red", pr * k); me.glow("blue", pb * k); police_l[0].light_energy = pr * (0.9 + 3.2 * L.dark); police_l[1].light_energy = pb * (0.9 + 3.2 * L.dark)
	me.lights(L.dark, braking); sus.lights(L.dark, sus.v < sus.last_v - 0.02 or busted); for c in traffic: c.lights(L.dark, false)
	puff_t += dt
	if puff_t > 0.035:
		puff_t = 0.0
		if sliding: for q in [-0.84, 0.84]: _emit(me, Vector3(q, 0.1, 1.6), Color(0.88, 0.86, 0.82, 0.55), 0.8, 1.0)
		if damage > 0.55: _emit(sus, Vector3(rng.randf_range(-0.4, 0.4), 0.95, -1.6), Color(0.20, 0.19, 0.18, 0.42), 1.3, 1.1)
	_move_puffs(dt); _vol("skid", -15.0 if sliding else -60.0, dt)
	if sliding:
		for q in [-0.84, 0.84]:
			var t := me.transform; t.origin = road.at(me.s, me.x, 0.045) + me.basis * Vector3(q, 0, 1.5); t.basis = Basis(Vector3.UP, -road.heading(me.s) - phi).scaled_local(Vector3(1, 1, me.v * dt + 0.02)); skids.set_instance_transform(skid_i, t); skid_i = (skid_i + 1) % skids.instance_count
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
