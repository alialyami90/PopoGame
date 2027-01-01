class_name Gfx extends Node3D
## Everything about how the game looks that is not a model: light, sky, fog, bloom, reflections, particles, skid marks and
## the finishing pass. main.gd calls setup(), apply() on a look change, and step() once a frame after the camera has moved.

const LOOKS := [
	{name = "GOLDEN HOUR", top = "4d6285", mid = "c48f72", hor = "f2ae68", ground = "59473c", fog = "d8965c", sun = "ffa552", sun_e = 2.3, sun_rot = Vector3(-9, 173, 0), sun_size = 0.99935, amb_e = 0.75, fog_b = 20.0, fog_e = 470.0, scatter = 0.20, cloud = "ffb48a", shade = "7c6878", cloud_a = 1.0, near = "8a6a5c", far = "b08568", lit = 0.5, dark = 0.45, glow = 1.0, bloom = 0.30, shafts = 0.55, wet = 0.22, gloss = 1.0, mirage = 0.0, wall = "5d4438", sat = 0.90, con = 1.06, sh = Vector3(0.030, 0.022, 0.034), hi = Vector3(1.04, 0.99, 0.90), road = "fff0e0", stars = 0.0, smoke_sky = "7d7078", smoke_sun = "ffb878"},
	{name = "NIGHT SHIFT", top = "0a1626", mid = "16283a", hor = "54423a", ground = "15151a", fog = "2b2a2e", sun = "8fb0dc", sun_e = 0.30, sun_rot = Vector3(-30, 196, 0), sun_size = 0.99990, amb_e = 2.6, fog_b = 20.0, fog_e = 430.0, scatter = 0.0, cloud = "4a4a52", shade = "1c222b", cloud_a = 0.75, near = "10151a", far = "1e2226", lit = 1.0, dark = 1.0, glow = 0.35, bloom = 0.9, shafts = 0.0, wet = 1.0, gloss = 0.0, mirage = 0.0, wall = "141619", sat = 0.95, con = 1.06, sh = Vector3(0.010, 0.017, 0.028), hi = Vector3(1.03, 1.0, 0.94), road = "e6dccf", stars = 1.0, smoke_sky = "39424f", smoke_sun = "6c6a68"}]

const GONE := Transform3D(Basis(Vector3.RIGHT * 0.001, Vector3.UP * 0.001, Vector3.BACK * 0.001), Vector3(0, -50, 0))
const HUGE := AABB(Vector3.ONE * -9000, Vector3.ONE * 18000)
const LAMP := Color(1, 0.66, 0.34)

var g; var road: Highway; var L: Dictionary = LOOKS[0]
var env := Environment.new(); var sky_mat := ShaderMaterial.new(); var sun := DirectionalLight3D.new(); var grade := ShaderMaterial.new()
var police: Array[OmniLight3D] = []; var beam := SpotLight3D.new(); var overhead: Array[OmniLight3D] = []; var cones: Array[MeshInstance3D] = []; var cone_mat := ShaderMaterial.new()
var rng := RandomNumberGenerator.new(); var flash_r := 0.0; var flash_b := 0.0; var hit := 0.0; var speed := 0.0
var puffs := Pool.new(); var hot := Pool.new(); var bits := Pool.new(); var puff_mat := ShaderMaterial.new()
var skids := MultiMesh.new(); var skid_i := 0; var skid_last := {}
var smoke_t := 0.0; var air_t := 0.0; var litter_t := 0.0
var slow_t := 0.0; var level := 0          # automatic quality: 0 = full, higher = cheaper
var preparing := false                     # warm.gd is at work, so slow pictures say nothing about this phone
const NOTE := "user://quality.txt"; static var reached := -1   # the step this phone settled on, so that each chase does not have to find it again

class Pool:  # fixed number of particles, moved here and drawn with a single draw call
	var mm := MultiMesh.new(); var list: Array[Dictionary] = []; var next := 0; var live := 0
	func make(n: int, mesh: Mesh, parent: Node3D):
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n
		for k in n: list.append({t = 9.0, life = 1.0, p = Vector3.ZERO}); hide(k)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = HUGE; parent.add_child(mi)
	func hide(k: int): mm.set_instance_transform(k, GONE); mm.set_instance_color(k, Color(1, 1, 1, 0))
	func add(d: Dictionary): d.t = 0.0; list[next] = d; next = (next + 1) % list.size()
	func shift(d: Vector3): for q in list: q.p -= d

func setup(game, r: Highway):
	g = game; road = r; rng.seed = 11; _world(); _lights(); _particles()
	var layer := CanvasLayer.new(); layer.layer = 0; add_child(layer); var c := ColorRect.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); c.material = grade; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(c)
	if OS.has_feature("mobile"):
		if reached < 0: reached = clampi(int(FileAccess.get_file_as_string(NOTE)) - 1, 0, 4) if FileAccess.file_exists(NOTE) else 0   # a new start tries one step better
		for k in reached: _cheaper()

func _world():
	sky_mat.shader = load("res://shaders/sky.gdshader"); sky_mat.set_shader_parameter("skyline", load("res://textures/skyline.png")); sky_mat.set_shader_parameter("clouds", load("res://textures/clouds.png"))
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128; env.background_mode = Environment.BG_SKY; env.sky = sky
	# light from the sky itself, so surfaces facing up, sideways and down all get a different colour
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0
	env.glow_enabled = true; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN; env.glow_hdr_threshold = 1.0; env.glow_hdr_scale = 1.6; env.glow_hdr_luminance_cap = 6.0
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_sky_affect = 0.0; env.fog_depth_curve = 0.9; env.fog_density = 1.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	# pancake_size is how far towards the sun things can stand and still cast: too short, and building shadows stop dead a few metres ahead of the car
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 320; sun.directional_shadow_split_1 = 0.075; sun.directional_shadow_split_2 = 0.16; sun.directional_shadow_split_3 = 0.40; sun.directional_shadow_pancake_size = 260.0; sun.directional_shadow_blend_splits = false; sun.directional_shadow_fade_start = 0.8; sun.shadow_bias = 0.02; sun.shadow_blur = 1.3; sun.shadow_normal_bias = 2.2; add_child(sun)
	grade.shader = load("res://shaders/grade.gdshader")
	if OS.has_feature("mobile"): get_viewport().scaling_3d_scale = 0.85

func _lights():
	var me: Car = g.me
	for k in 2: var o := OmniLight3D.new(); o.light_color = [Color(1, 0.08, 0.05), Color(0.1, 0.25, 1)][k]; o.omni_range = 16; o.omni_attenuation = 1.2; o.position = Vector3([0.9, -0.9][k], 2.1, 0.3); me.add_child(o); police.append(o)
	beam.position = Vector3(0, 0.9, -2.9); beam.rotation_degrees = Vector3(-3, 0, 0); beam.spot_range = 70; beam.spot_angle = 32; beam.spot_attenuation = 0.8; beam.spot_angle_attenuation = 2.2; beam.light_color = Color(1, 0.9, 0.74); me.add_child(beam)
	for k in 2:  # the street lamps that matter to the cars: one behind, one ahead. Layer 2 holds cars only
		var o := OmniLight3D.new(); o.light_color = LAMP; o.omni_range = 34; o.omni_attenuation = 1.0; o.light_cull_mask = 2; o.light_specular = 1.5; add_child(o); overhead.append(o)
	cone_mat.shader = load("res://shaders/beam.gdshader"); var cm := CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 2.6; cm.height = 17; cm.radial_segments = 20; cm.rings = 1; cm.cap_top = false; cm.cap_bottom = false; cm.material = cone_mat
	for c in [me, g.sus] + g.traffic:
		for q in [-0.7, 0.7]:
			var m := MeshInstance3D.new(); m.mesh = cm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(88)), Vector3(q * 1.25, 0.42, -c.half - 8.4)); m.visibility_range_end = 70; c.body.add_child(m); cones.append(m)

func _particles():
	var q := QuadMesh.new(); q.size = Vector2.ONE; puff_mat.shader = load("res://shaders/puff.gdshader"); puff_mat.set_shader_parameter("atlas", load("res://textures/puffs.png")); q.material = puff_mat; puffs.make(150, q, self)
	var h := QuadMesh.new(); h.size = Vector2.ONE; var hm := ShaderMaterial.new(); hm.shader = load("res://shaders/streak.gdshader"); h.material = hm; hot.make(200, h, self)
	var b := BoxMesh.new(); b.size = Vector3(1, 0.12, 0.7); var bm := StandardMaterial3D.new(); bm.vertex_color_use_as_albedo = true; bm.vertex_color_is_srgb = true; bm.roughness = 0.35; bm.metallic = 0.2; b.material = bm; bits.make(90, b, self)
	skids.transform_format = MultiMesh.TRANSFORM_3D; skids.use_colors = true; var s := PlaneMesh.new(); s.size = Vector2(0.24, 1.0); var km := StandardMaterial3D.new(); km.albedo_texture = _tread(); km.vertex_color_use_as_albedo = true; km.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; km.roughness = 0.45; km.metallic_specular = 0.3; s.material = km; skids.mesh = s; skids.instance_count = 900; clear_skids()
	var mi := MultiMeshInstance3D.new(); mi.multimesh = skids; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = HUGE; add_child(mi)
func _tread() -> ImageTexture:  # soft-edged rubber with two grooves, the same along its length so pieces join invisibly
	var im := Image.create(32, 4, false, Image.FORMAT_RGBA8)
	for x in 32: var f := absf(x - 15.5) / 15.5; var a := smoothstep(1.0, 0.72, f) * (1.0 - 0.35 * exp(-pow((f - 0.35) / 0.08, 2))); for y in 4: im.set_pixel(x, y, Color(0.02, 0.019, 0.018, a))
	return ImageTexture.create_from_image(im)
func clear_skids():
	for k in skids.instance_count: skids.set_instance_transform(k, GONE); skids.set_instance_color(k, Color.WHITE)
	skid_last.clear()

func apply(look: int, retro: bool):
	L = LOOKS[look]; var sm := sky_mat
	for p in [["top", "top"], ["mid", "mid"], ["horizon", "hor"], ["ground", "ground"], ["sun_color", "sun"], ["cloud_color", "cloud"], ["cloud_shade", "shade"], ["city_near", "near"], ["city_far", "far"]]: sm.set_shader_parameter(p[0], Color(L[p[1]]))
	sun.rotation_degrees = L.sun_rot; sun.light_color = Color(L.sun); sun.light_energy = L.sun_e; sun.light_specular = 0.35 if L.shafts > 0 else 0.7; sun.shadow_enabled = L.dark < 0.8  # the moon is too faint to be worth a shadow pass
	for p in [["sun_dir", sun.basis.z], ["sun_glow", L.glow], ["sun_size", L.sun_size], ["sun_power", 7.0 if L.dark < 0.9 else 3.0], ["cloud_amount", L.cloud_a], ["city_lights", L.lit], ["stars", L.stars]]: sm.set_shader_parameter(p[0], p[1])
	env.ambient_light_energy = L.amb_e; env.ambient_light_sky_contribution = 1.0; env.fog_light_color = Color(L.fog); env.fog_depth_begin = L.fog_b; env.fog_depth_end = L.fog_e; env.fog_sun_scatter = L.scatter; env.glow_intensity = L.bloom; env.glow_bloom = 0.02 + 0.05 * L.dark
	for p in [["saturation", "sat"], ["contrast", "con"], ["shadows", "sh"], ["highlights", "hi"], ["shafts", "shafts"]]: grade.set_shader_parameter(p[0], L[p[1]])
	grade.set_shader_parameter("retro", 1.0 if retro else 0.0); grade.set_shader_parameter("sun_tint", Color(L.sun))
	var n: float = clampf((L.dark - 0.5) * 2.0, 0, 1)
	for p in [["tint", Color(L.road)], ["wet", L.wet], ["gloss", L.gloss], ["mirage", L.mirage], ["mirage_col", Color(L.hor)], ["night", n]]: road.mats.road.set_shader_parameter(p[0], p[1])
	for k in ["wall", "ground", "building", "plain", "steel", "frond", "shrub", "grass"]: road.mats[k].set_shader_parameter("night", n)
	road.mats.building.set_shader_parameter("lit", 1.5 * L.lit); road.mats.ads.emission_energy_multiplier = 0.85 * L.dark; road.mats.signs.emission_energy_multiplier = 0.5 * L.dark; road.mats.lamp.emission_energy_multiplier = 9.0 * L.dark
	road.set_night(L.dark > 0.8); beam.light_energy = 40.0 * L.dark; beam.visible = L.dark > 0.3
	for c in [g.me, g.sus] + g.traffic: c.mat.set_shader_parameter("night", n); c.mat.set_shader_parameter("wall_col", Color(L.wall))
	for o in overhead: o.visible = n > 0.0
	for m in cones: m.visible = L.dark > 0.3
	cone_mat.set_shader_parameter("power", 0.10 * L.dark)
	for p in [["sun_dir", sun.basis.z], ["sun_col", Color(L.smoke_sun)], ["sky_col", Color(L.smoke_sky)]]: puff_mat.set_shader_parameter(p[0], p[1])

func guest(m: ShaderMaterial, s: float, x: float):  # for cars that come and go: call it every frame for the same reflections as the others
	var h := road.heading(s); m.set_shader_parameter("night", clampf((L.dark - 0.5) * 2.0, 0, 1)); m.set_shader_parameter("wall_col", Color(L.wall)); m.set_shader_parameter("pose", Vector4(fmod(s, 48.0 * 17.0 * 20.0), x, cos(h), sin(h))); m.set_shader_parameter("town", 0.25 + 0.75 * road.city(s))

# ---------------------------------------------------------------- things that happen
func _drift(n: float) -> Vector3: return Vector3(rng.randf_range(-n, n), rng.randf_range(-n, n), rng.randf_range(-n, n))
func puff(c: Car, at: Vector3, col: Color, life: float, size: float, keep := 0.72, rise := 1.0):
	var t := c.transform; puffs.add({p = t * at, v = -t.basis.z * c.v * keep + _drift(1.1) + Vector3.UP * rise, c = col, life = life * rng.randf_range(0.8, 1.2), z = size * rng.randf_range(0.75, 1.3), r = rng.randf() * TAU, w = rng.randf_range(-1.2, 1.2), k = float(rng.randi_range(0, 3)), y = road.elevation(c.s)})
func spark(c: Car, at: Vector3, out: Vector3, n: int, force := 1.0):
	var t := c.transform
	for k in n: hot.add({p = t * (at + _drift(0.12)), v = -t.basis.z * c.v * rng.randf_range(0.55, 0.95) + t.basis * (out * rng.randf_range(1, 6) * force) + _drift(2.2 * force) + Vector3.UP * rng.randf_range(0.5, 4.5) * force, c = Color(1, rng.randf_range(0.45, 0.8), rng.randf_range(0.12, 0.35)), life = rng.randf_range(0.25, 0.8), z = rng.randf_range(0.018, 0.042), fall = 11.0, len = 0.045, e = 9.0, y = road.elevation(c.s)})
func debris(c: Car, at: Vector3, n: int, glass := false):
	var t := c.transform
	for k in n:
		var col: Color = [Color(0.75, 0.82, 0.80), Color(0.9, 0.35, 0.12), Color(0.65, 0.64, 0.6)][rng.randi_range(0, 2)] if glass else [Color(0.15, 0.14, 0.13), Color(0.5, 0.5, 0.48), Color(0.7, 0.69, 0.64)][rng.randi_range(0, 2)]
		bits.add({p = t * (at + _drift(0.25)), v = -t.basis.z * c.v * rng.randf_range(0.6, 1.0) + _drift(3.0) + Vector3.UP * rng.randf_range(1.5, 5.5), c = col, life = rng.randf_range(0.9, 2.2), z = rng.randf_range(0.03, 0.085) if glass else rng.randf_range(0.05, 0.17), ax = _drift(1).normalized(), w = rng.randf_range(8, 24), fall = 13.0, drag = 0.3, y = road.elevation(c.s)})
func crash(a: Car, b: Car, f: float):
	hit = minf(1.0, hit + 0.35 + f * 0.5); var mid := a.transform.affine_inverse() * ((a.position + b.position) * 0.5) if b else Vector3.ZERO; mid.y = 0.6
	spark(a, mid, Vector3(0, 0.4, 0.3), int(18 + 30 * f), 1.3); debris(a, mid, int(5 + 12 * f), true)
	for k in 3: puff(a, mid, Color(0.72, 0.69, 0.64, 0.35), 0.7, 1.4, 0.8)
func scrape(c: Car, side: float):
	hit = maxf(hit, 0.12); spark(c, Vector3(side, rng.randf_range(0.35, 0.75), rng.randf_range(-2.2, 1.6)), Vector3(-side * 0.5, 0.3, 0.6), 4)
	if rng.randf() < 0.4: puff(c, Vector3(side, 0.3, 0.5), Color(0.72, 0.68, 0.60, 0.30), 0.6, 0.9, 0.55)

func rebase(moved: Vector3): puffs.shift(moved); hot.shift(moved); bits.shift(moved); clear_skids()

# ---------------------------------------------------------------- every frame
func step(dt: float):
	var me: Car = g.me; var sus: Car = g.sus; hit = maxf(0.0, hit - dt * 2.2); speed = lerpf(speed, clampf((me.v - 18.0) / 34.0, 0, 1), 1 - exp(-4 * dt))
	_strobe(me, sus); _emit(dt, me, sus); _advance(dt); _street(me, sus); _finish(me)
	if OS.has_feature("mobile"): _pace(dt)

func _strobe(me: Car, sus: Car):
	var f := fmod(g.time * 2.1, 1.0); flash_r = 1.0 if (f < 0.12 or (f > 0.2 and f < 0.34)) else 0.0; flash_b = 1.0 if (f > 0.5 and f < 0.62) or (f > 0.7 and f < 0.84) else 0.0; var k: float = 0.55 + 0.45 * L.dark
	me.bar[0].emission_energy_multiplier = flash_r * 14.0; me.bar[1].emission_energy_multiplier = flash_b * 14.0; me.glow("red", flash_r * k); me.glow("blue", flash_b * k)
	police[0].light_energy = flash_r * (0.7 + 1.7 * L.dark); police[1].light_energy = flash_b * (0.7 + 2.2 * L.dark)
	me.lights(L.dark, g.braking); sus.lights(L.dark, sus.v < sus.last_v - 0.02 or g.busted); for c in g.traffic: c.lights(L.dark, false)
	puff_mat.set_shader_parameter("flash_pos", me.position + Vector3.UP * 1.7); puff_mat.set_shader_parameter("flash_col", Color(1, 0.1, 0.06) if flash_r > 0 else Color(0.12, 0.28, 1)); puff_mat.set_shader_parameter("flash", maxf(flash_r, flash_b) * (0.25 + 0.9 * L.dark))

func _emit(dt: float, me: Car, sus: Car):
	smoke_t += dt; air_t += dt; litter_t += dt
	if smoke_t > 0.028:
		smoke_t = 0.0; var slip := clampf(absf(me.yaw - g.phi) * 7.0, 0.25, 1.0)
		if g.sliding or g.audio.squeal > 0.45: for q in [-0.84, 0.84]: puff(me, Vector3(q, 0.15, 1.6), Color(0.93, 0.92, 0.90, 0.34 + 0.34 * slip), 1.15, 1.25 + slip * 0.7, 0.55, 0.7)
		if absf(sus.steer) > 0.55 and sus.v > 20 and not g.busted: for q in [-0.85, 0.85]: puff(sus, Vector3(q, 0.15, 1.4), Color(0.90, 0.88, 0.85, 0.30), 0.9, 1.1, 0.55, 0.6)
		if g.damage > 0.45: puff(sus, Vector3(rng.randf_range(-0.4, 0.4), 0.95, -1.5), Color(0.30, 0.29, 0.28, 0.5 * clampf((g.damage - 0.45) * 2.5, 0.25, 1)), 1.5, 1.15, 0.62, 1.8)
		if g.damage > 0.75 and rng.randf() < 0.3: spark(sus, Vector3(0, 0.25, 2.3), Vector3(0, 0.2, 0.6), 2, 0.6)
		for c in [me, sus]:  # dust off the gritty shoulder
			if (c.x > 6.3 or c.x < -5.2) and c.v > 15 and rng.randf() < 0.6: puff(c, Vector3(0.84 * signf(c.x), 0.12, 1.7), Color(0.80, 0.70, 0.55, 0.32), 1.1, 1.3, 0.35, 0.5)
	if air_t > 0.05 and me.v > 30:  # air rushing past
		air_t = 0.0; var x := rng.randf_range(2.0, 7.0) * (1 if rng.randf() < 0.5 else -1)
		hot.add({p = road.at(me.s + rng.randf_range(14, 34), me.x + x, rng.randf_range(0.3, 3.6)), v = Vector3.ZERO, c = Color(L.sun).lerp(Color(L.hor), 0.5), life = 0.8, z = 0.016, fall = 0.0, fixed = -road.frame(me.s + 15).basis.z * rng.randf_range(0.7, 1.6), e = 0.10 + 0.35 * speed, y = -1e6})
	if litter_t > 0.5:  # leaves and paper on the shoulder, thrown about by whoever passes
		litter_t = 0.0; var s := me.s + rng.randf_range(50, 90); var paper := rng.randf() < 0.3
		bits.add({p = road.at(s, [-6.2, 7.6, 8.0][rng.randi_range(0, 2)] + rng.randf_range(-0.9, 0.5), 0.05), v = Vector3.ZERO, c = Color(0.86, 0.83, 0.74) if paper else Color(0.50, 0.38, 0.20), life = 6.0, z = 0.24 if paper else 0.12, ax = _drift(1).normalized(), w = 0.0, fall = 2.6, drag = 1.6, y = road.elevation(s), light = true})
	if g.sliding: for q in [-0.84, 0.84]: _skid(me, q, clampf(0.35 + absf(me.yaw - g.phi) * 3.0, 0, 0.72))
	else: for q in [-0.84, 0.84]: skid_last.erase(q)

func _skid(me: Car, q: float, a: float): skid(q, me, Vector3(q, 0, 1.5), a)
func skid(q, c: Car, at: Vector3, a: float):  # one tyre's mark; q names the tyre, and skid_last.erase(q) lifts it off the road
	var p := road.at(c.s, c.x, 0.045) + Basis(Vector3.UP, -road.heading(c.s) - c.yaw) * at
	if skid_last.has(q):
		var d: Vector3 = p - skid_last[q]; var n := d.length()
		if n < 0.25: return
		if n < 6.0: var z := d / n; var x := Vector3.UP.cross(z).normalized(); skids.set_instance_transform(skid_i, Transform3D(Basis(x, z.cross(x), z * n), (p + skid_last[q]) * 0.5)); skids.set_instance_color(skid_i, Color(1, 1, 1, a)); skid_i = (skid_i + 1) % skids.instance_count
	skid_last[q] = p

func _advance(dt: float):
	for k in puffs.list.size():
		var q := puffs.list[k]
		if q.t >= q.life: continue
		q.t += dt; q.p += q.v * dt; q.v *= exp(-1.5 * dt); var f: float = q.t / q.life
		if f >= 1.0: puffs.hide(k); continue
		var s: float = q.z * (0.40 + 1.9 * sqrt(f)); puffs.mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * s), q.p + Vector3.UP * s * 0.32)); puffs.mm.set_instance_color(k, Color(q.c, q.c.a * pow(1 - f, 1.4) * minf(1, f * 10))); puffs.mm.set_instance_custom_data(k, Color(q.r + q.w * q.t, q.k, q.y))
	for k in hot.list.size():
		var q := hot.list[k]
		if q.t >= q.life: continue
		q.t += dt; q.v.y -= q.fall * dt; q.p += q.v * dt; var f: float = q.t / q.life
		if f >= 1.0: hot.hide(k); continue
		if q.p.y < q.y + 0.03: q.p.y = q.y + 0.03; q.v.y = absf(q.v.y) * 0.45
		# a spark's streak is what it covers while the shutter is open, seen from our moving car
		var seen: Vector3 = q.fixed if q.has("fixed") else (q.v - _cam_v) * q.len; var fade := (1 - f) if q.fall > 0 else sin(f * PI)
		hot.mm.set_instance_transform(k, Transform3D(Basis(Vector3.RIGHT * q.z, seen + Vector3(0, 0.02, 0), Vector3.BACK * q.z), q.p)); var b: float = q.e * (0.3 + 0.7 * fade) if q.fall > 0 else q.e; hot.mm.set_instance_color(k, Color(q.c.r * b, q.c.g * b * (1.0 - 0.3 * f), q.c.b * b * (1 - 0.6 * f), fade))
	var me: Car = g.me
	for k in bits.list.size():
		var q := bits.list[k]
		if q.t >= q.life: continue
		q.t += dt; var f: float = q.t / q.life
		if f >= 1.0: bits.hide(k); continue
		if q.has("light"):
			for c in [me, g.sus]:
				var d: Vector3 = q.p - c.position
				if d.length_squared() < 12.0 and q.w < 3.0: q.v = -c.basis.z * c.v * rng.randf_range(0.25, 0.5) + Vector3(d.x, 0, d.z).normalized() * 2.0 + Vector3.UP * rng.randf_range(2, 5); q.w = rng.randf_range(6, 14)
		q.v.y -= q.fall * dt; q.v *= exp(-q.drag * dt); q.p += q.v * dt
		if q.p.y < q.y + 0.04: q.p.y = q.y + 0.04; q.v = Vector3(q.v.x * 0.75, absf(q.v.y) * 0.35, q.v.z * 0.75); q.w *= 0.8
		bits.mm.set_instance_transform(k, Transform3D(Basis(q.ax, q.w * q.t).scaled(Vector3.ONE * q.z * minf(1, (1 - f) * 6)), q.p)); bits.mm.set_instance_color(k, q.c)

var _cam_v := Vector3.ZERO
func _street(me: Car, sus: Car):
	_cam_v = -me.basis.z * me.v
	var k0 := int(me.s / Highway.CHUNK); var ps := PackedVector3Array(); var lit: bool = L.dark > 0.8
	if lit:
		for k in 8: ps.append(road.at(maxf(0, (k0 - 1 + k) * Highway.CHUNK), Highway.MEDIAN + (2.95 if k % 2 else 2.95), 10.0))
		for n in ["wall", "ground", "building", "plain", "steel", "frond", "shrub", "grass"]: road.mats[n].set_shader_parameter("lamp_pos", ps)
		for k in 2: var s := (k0 + k) * Highway.CHUNK; overhead[k].position = road.at(s, Highway.MEDIAN + 2.95, 9.6); overhead[k].light_energy = 9.0 * smoothstep(48.0, 20.0, absf(s - me.s))
	road.mats.road.set_shader_parameter("town", road.city(me.s + 40))
	for c in [me, sus] + g.traffic: var h := road.heading(c.s); c.mat.set_shader_parameter("pose", Vector4(fmod(c.s, 48.0 * 17.0 * 20.0), c.x, cos(h), sin(h))); c.mat.set_shader_parameter("town", 0.25 + 0.75 * road.city(c.s))
	var st := me.v * 0.010 if level < 2 else 0.0
	for n in ["road", "wall", "ground", "steel"]: road.mats[n].set_shader_parameter("streak", st)
	# up to six lights thrown onto the road: our strobes, our tail lights, then the nearest cars
	var p := PackedVector3Array(); var col := PackedColorArray(); var b := me.transform; var red := Color(1, 0.05, 0.03)
	p.append(b * Vector3(0.4, 1.7, 0.4)); col.append(Color(1, 0.07, 0.04) * flash_r * (0.45 + 1.4 * L.dark)); p.append(b * Vector3(-0.4, 1.7, 0.4)); col.append(Color(0.08, 0.22, 1) * flash_b * (0.45 + 2.3 * L.dark))
	p.append(b * Vector3(0, 0.75, me.half + 0.1)); col.append(red * ((1.7 if g.braking else 0.5) * (0.25 + 0.75 * L.dark) if L.dark > 0.1 or g.braking else 0.0))
	var near: Array = ([sus] + g.traffic).filter(func(c): return c.s > me.s - 6 and c.s < me.s + 120); near.sort_custom(func(a, c): return absf(a.s - me.s) < absf(c.s - me.s))
	for c in near.slice(0, 3): p.append(c.transform * Vector3(0, 0.75, (c.half + 0.1))); col.append((red * 1.5 if c.dir > 0 else Color(0, 0, 0)) * L.dark)
	while p.size() < 6: p.append(Vector3(0, -900, 0)); col.append(Color.BLACK)
	var cv := PackedVector3Array(); for c in col: cv.append(Vector3(c.r, c.g, c.b))
	road.mats.road.set_shader_parameter("spot_pos", p); road.mats.road.set_shader_parameter("spot_col", cv)

func _finish(me: Car):  # tell the finishing pass where the road, our car and the sun are on the picture
	var cam: Camera3D = g.cam; var size := get_viewport().get_visible_rect().size; var ahead := road.at(me.s + 150, 0, 1.0)
	if not cam.is_position_behind(ahead): grade.set_shader_parameter("heading", cam.unproject_position(ahead) / size)
	var lo := Vector2.ONE * 9; var hi := Vector2.ONE * -9
	for x in [-1.05, 1.05]: for y in [0.0, 1.75]: for z in [-me.half, me.half]:
		var w: Vector3 = me.transform * Vector3(x, y, z)
		if not cam.is_position_behind(w): var u := cam.unproject_position(w) / size; lo = lo.min(u); hi = hi.max(u)
	grade.set_shader_parameter("car_box", Vector4((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, maxf(0.01, (hi.x - lo.x) / 2), maxf(0.01, (hi.y - lo.y) / 2)))
	var sp := cam.global_position + sun.basis.z * 500.0; var v := 0.0; var uv := Vector2(0.5, 0.3)
	if L.shafts > 0 and not cam.is_position_behind(sp): uv = cam.unproject_position(sp) / size; var off := maxf(absf(uv.x - 0.5), absf(uv.y - 0.5)) - 0.5; v = smoothstep(0.35, 0.0, off)
	grade.set_shader_parameter("sun", Vector3(uv.x, uv.y, v)); grade.set_shader_parameter("speed", speed); grade.set_shader_parameter("hit", hit)

func _pace(dt: float):  # phones differ a lot: if this one can't hold 50 frames a second, give up the costliest things first
	slow_t = maxf(0.0, slow_t + (dt if dt > 0.020 else -dt * 0.5))
	if preparing: slow_t = 0.0
	if slow_t < 2.5 or level > 3 or g.time < 4.0: return
	slow_t = 0.0; _cheaper(); reached = level; var f := FileAccess.open(NOTE, FileAccess.WRITE); if f: f.store_string(str(level))
func _cheaper():
	level += 1; var vp := get_viewport()
	match level:
		1: vp.scaling_3d_scale = 0.72
		2: grade.set_shader_parameter("rich", false)
		3: vp.scaling_3d_scale = 0.6; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = 110; sun.directional_shadow_split_1 = 0.16
		4: env.glow_enabled = false; vp.msaa_3d = Viewport.MSAA_DISABLED
