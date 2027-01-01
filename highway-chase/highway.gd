class_name Highway extends Node3D
## Endless curving highway. Everything is addressed in road coordinates:
## s = metres along the road, x = metres right of our middle lane, h = height.

const STEP := 2.0
const CHUNK := 48.0
const AHEAD := 11
const LANES := [-3.7, 0.0, 3.7]
const MEDIAN := -7.3          # barrier centre; the far carriageway mirrors ours around it
const EDGE := 8.6             # outer edge of our tarmac
const WALL_L := -6.85         # faces of the barriers that cars run into
const WALL_R := 8.62
const BAY := 3.6
const FLOOR := 3.4

class Mb:  # small mesh builder
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var i := PackedInt32Array(); var tan := PackedFloat32Array()
	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, ua: Vector2, ub: Vector2, ud: Vector2, ue: Vector2, c0 := Color.WHITE, c1 := Color.WHITE):
		var k := v.size()
		v.append_array([a, b, d, e]); n.append_array([nn, nn, nn, nn]); u.append_array([ua, ub, ud, ue]); c.append_array([c0, c0, c1, c1])
		if (b - a).cross(d - a).dot(nn) > 0.0: i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
		else: i.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	func box(t: Transform3D, size: Vector3, col := Color.WHITE, uvs := 0.25):
		var h := size * 0.5
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var nn := Vector3.ZERO; nn[ax] = sg
				var p := Vector3.ZERO; p[(ax + 1) % 3] = h[(ax + 1) % 3]; var q := Vector3.ZERO; q[(ax + 2) % 3] = h[(ax + 2) % 3]
				var o := nn * h; var a := p.length() * 2 * uvs; var b := q.length() * 2 * uvs
				quad(t * (o - p - q), t * (o + p - q), t * (o + p + q), t * (o - p + q), (t.basis * nn).normalized(), Vector2(0, 0), Vector2(a, 0), Vector2(a, b), Vector2(0, b), col, col)
	func tube(pts: Array, rad: Array, sides: int, col := Color.WHITE):
		for k in pts.size() - 1:
			for j in sides:
				var a0 := TAU * j / sides; var a1 := TAU * (j + 1) / sides
				var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
				quad(pts[k] + d0 * rad[k], pts[k] + d1 * rad[k], pts[k + 1] + d1 * rad[k + 1], pts[k + 1] + d0 * rad[k + 1], (d0 + d1).normalized(), Vector2(float(j) / sides, k), Vector2(float(j + 1) / sides, k), Vector2(float(j + 1) / sides, k + 1), Vector2(float(j) / sides, k + 1), col, col)
	func commit(m: ArrayMesh, mat: Material):
		if v.is_empty(): return
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = i
		if not tan.is_empty(): a[Mesh.ARRAY_TANGENT] = tan
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_material(m.get_surface_count() - 1, mat)

var px := PackedFloat64Array([0.0]); var pz := PackedFloat64Array([0.0]); var ph := PackedFloat64Array([0.0])
var ox := 0.0; var oz := 0.0
var chunks := {}
var mats := {}; var kit := {}
var night_nodes: Array[Node3D] = []
var night := false

# ---------------------------------------------------------------- path
func curvature(s: float) -> float:
	var ease := smoothstep(60.0, 260.0, s)
	return ease * (0.0027 * cos(s / 190.0) + 0.0018 * cos(s / 88.0 + 1.3))
func elevation(s: float) -> float:
	return smoothstep(0.0, 400.0, s) * (3.4 * sin(s / 150.0) + 1.3 * sin(s / 63.0 + 0.7))
func _extend(s: float):
	while px.size() * STEP < s + STEP * 2:
		var k := px.size() - 1; var h := ph[k]
		ph.append(h + curvature(k * STEP) * STEP); px.append(px[k] + sin(h) * STEP); pz.append(pz[k] - cos(h) * STEP)
func heading(s: float) -> float:
	_extend(s); var f: float = max(s, 0.0) / STEP; var k := int(f); return lerpf(ph[k], ph[k + 1], f - k)
func at(s: float, x := 0.0, h := 0.0) -> Vector3:
	_extend(s); var f: float = max(s, 0.0) / STEP; var k := int(f); f -= k
	var a := lerpf(ph[k], ph[k + 1], f)
	return Vector3(px[k] + (px[k + 1] - px[k]) * f - ox + cos(a) * x, elevation(s) + h, pz[k] + (pz[k + 1] - pz[k]) * f - oz + sin(a) * x)
func frame(s: float, x := 0.0, h := 0.0, yaw := 0.0) -> Transform3D:
	var slope := (elevation(s + 1.5) - elevation(s - 1.5)) / 3.0
	return Transform3D(Basis(Vector3.UP, -heading(s) - yaw) * Basis(Vector3.RIGHT, atan(slope)), at(s, x, h))
func rebase(s: float) -> Vector3:  # keep coordinates small on long drives
	var p := at(s); var d := Vector3(p.x, 0, p.z); ox += p.x; oz += p.z
	for c in chunks.values(): c.position -= d
	return d

# ---------------------------------------------------------------- scenery rules
static func has_gantry(k: int) -> bool: return k % 9 == 4     # signs across the road, 30 m into the chunk
static func has_overpass(k: int) -> bool: return k % 17 == 9  # bridge across the road, 24 m into the chunk
func city(s: float) -> float: return smoothstep(-0.25, 0.35, sin(s / 390.0 + 0.9))
func hills(s: float, left: bool) -> float: return smoothstep(0.1, 0.8, sin(s / 390.0 + 4.0 + (0.5 if left else 0.0)))
func ground_h(s: float, d: float, left: bool) -> float:  # d = metres beyond the tarmac edge
	var hl := hills(s, left)
	return -0.25 * smoothstep(0.0, 4.0, d) + hl * smoothstep(5.0, 48.0, d) * (9.0 + 4.0 * sin(s / 37.0 + (2.0 if left else 0.0)) + 2.0 * sin(s / 15.0))

func setup():
	var t := func(n): return load("res://textures/%s.png" % n)
	var m := func(n: String, rough: float, along := Vector2.ZERO, tex = null) -> ShaderMaterial:
		var k := ShaderMaterial.new(); k.shader = load("res://shaders/world.gdshader"); k.set_shader_parameter("rough", rough); k.set_shader_parameter("along", along); mats[n] = k
		if tex: k.set_shader_parameter("tex", tex)
		return k
	var rm := ShaderMaterial.new(); rm.shader = load("res://shaders/road.gdshader"); rm.set_shader_parameter("tex", t.call("road")); rm.set_shader_parameter("detail", t.call("road_detail")); mats.road = rm
	m.call("wall", 0.85, Vector2(1 / 12.0, 0), t.call("wall")); m.call("ground", 1.0, Vector2(0, 1 / 13.0), t.call("ground")).set_shader_parameter("detail", 1.0)
	var b: ShaderMaterial = m.call("building", 0.8, Vector2.ZERO, t.call("facades")); b.set_shader_parameter("lit_tex", t.call("facades_lit")); b.set_shader_parameter("glass_tex", t.call("facades_glass"))
	for n in ["ads", "signs"]:
		var a := StandardMaterial3D.new(); a.albedo_texture = t.call(n); a.roughness = 0.5; a.vertex_color_use_as_albedo = true; a.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; a.emission_enabled = true; a.emission_texture = t.call(n); a.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; a.emission = Color.WHITE; a.emission_energy_multiplier = 0.0; mats[n] = a
	m.call("plain", 0.75); m.call("steel", 0.38).set_shader_parameter("metal", 0.55)
	for n in [["frond", 0.35, 1.0], ["shrub", 0.07, 0.0], ["grass", 0.13, 0.0]]:
		var a := ShaderMaterial.new(); a.shader = load("res://shaders/foliage.gdshader"); a.set_shader_parameter("tex", t.call(n[0])); a.set_shader_parameter("sway", n[1]); a.set_shader_parameter("tip_u", n[2]); mats[n[0]] = a
	var lm := StandardMaterial3D.new(); lm.vertex_color_use_as_albedo = true; lm.emission_enabled = true; lm.emission = Color(1, 0.72, 0.4); lm.emission_energy_multiplier = 0.0; mats.lamp = lm
	var g := StandardMaterial3D.new(); g.albedo_texture = t.call("glow"); g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; g.disable_fog = true; g.albedo_color = Color(1, 0.66, 0.34, 0.95); mats.glow = g
	mats.glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; mats.glow.billboard_keep_scale = true
	_make_kit()

func _make_kit():
	for variant in 3:  # palms
		var r := RandomNumberGenerator.new(); r.seed = 40 + variant
		var tr := Mb.new(); var fr := Mb.new(); var H := 9.0 + variant * 1.7; var pts := []; var rad := []; var lean := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * 0.9
		for k in 7: var f := k / 6.0; pts.append(Vector3(0, H * f, 0) + lean * f * f); rad.append(lerpf(0.25, 0.13, f) + (0.12 if k == 0 else 0.0))
		tr.tube(pts, rad, 7, Color(0.36, 0.30, 0.235)); var topp: Vector3 = pts[6]
		for k in 22:
			var skirt := k >= 17; var a := k * 2.399 + r.randf() * 0.3; var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a)); var up := r.randf_range(0.15, 1.0) if not skirt else -1.0; var L := r.randf_range(2.9, 3.7) if not skirt else 2.0; var w := 0.75; var prev := topp; var col := Color.WHITE * r.randf_range(0.8, 1.1) if not skirt else Color(1.05, 0.82, 0.55); col.a = 1
			for q in 5:
				var f := (q + 1) / 5.0; var p := topp + out * L * (f - 0.22 * f * f) + Vector3.UP * L * (up * 0.62 * f - (0.95 if not skirt else 0.5) * f * f)
				fr.quad(prev - side * w, prev + side * w, p + side * w, p - side * w, (Vector3.UP * 1.4 + out).normalized(), Vector2(q / 5.0, 0), Vector2(q / 5.0, 1), Vector2(f, 1), Vector2(f, 0), col, col); prev = p
		var pm := ArrayMesh.new(); tr.commit(pm, mats.plain); fr.commit(pm, mats.frond); kit["palm%d" % variant] = pm
	var s := Mb.new()
	for k in 3: var d := Vector3(cos(k * 1.047), 0, sin(k * 1.047)); s.quad(-d, d, d + Vector3.UP * 1.9, -d + Vector3.UP * 1.9, Vector3(0.2, 1, 0.3).normalized(), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Color(0.62, 0.62, 0.6), Color.WHITE)
	var sm := ArrayMesh.new(); s.commit(sm, mats.shrub); kit.shrub = sm
	var gr := Mb.new()
	for k in 2: var d := Vector3(cos(k * 1.57 + 0.4), 0, sin(k * 1.57 + 0.4)) * 0.85; gr.quad(-d, d, d + Vector3.UP * 0.8, -d + Vector3.UP * 0.8, Vector3.UP, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Color(0.55, 0.55, 0.5), Color.WHITE)
	var gm := ArrayMesh.new(); gr.commit(gm, mats.grass); kit.grass = gm
	var I := Transform3D.IDENTITY; var l := Mb.new(); var lh := Mb.new(); var grey := Color(0.46, 0.45, 0.42)
	l.tube([Vector3(0, 0.8, 0), Vector3(0, 9.6, 0)], [0.11, 0.07], 6, grey)
	for q in [-1.0, 1.0]:
		l.tube([Vector3(0, 9.3, 0), Vector3(q * 1.2, 10.0, 0), Vector3(q * 2.6, 10.15, 0)], [0.05, 0.045, 0.04], 5, grey); l.box(I.translated(Vector3(q * 2.9, 10.14, 0)), Vector3(0.95, 0.15, 0.34), grey); lh.box(I.translated(Vector3(q * 2.95, 10.04, 0)), Vector3(0.7, 0.07, 0.26), Color(0.85, 0.82, 0.72))
	var lm := ArrayMesh.new(); l.commit(lm, mats.steel); lh.commit(lm, mats.lamp); kit.lamp = lm
	var p := Mb.new(); var wood := Color(0.27, 0.215, 0.165)
	p.tube([Vector3.ZERO, Vector3(0, 10.5, 0)], [0.17, 0.12], 6, wood); p.box(I.translated(Vector3(0, 9.7, 0)), Vector3(2.6, 0.14, 0.12), wood); p.box(I.translated(Vector3(0, 8.7, 0)), Vector3(1.9, 0.12, 0.12), wood)
	p.box(I.translated(Vector3(0.38, 7.9, 0)), Vector3(0.42, 0.75, 0.42), Color(0.4, 0.4, 0.38))
	for q in [-1.2, -0.5, 0.5, 1.2]: p.box(I.translated(Vector3(q, 9.86, 0)), Vector3(0.09, 0.2, 0.09), Color(0.5, 0.55, 0.5))
	var ppm := ArrayMesh.new(); p.commit(ppm, mats.plain); kit.pole = ppm
	var gq := QuadMesh.new(); gq.size = Vector2(3.4, 3.4); gq.material = mats.glow; kit.glow = gq

# ---------------------------------------------------------------- chunks
# A chunk takes long enough to work out to miss a frame on a phone. So a second thread does the thinking (_plan), and the
# main thread then puts the finished pieces in place, one per frame. That happens 500 m ahead, behind the haze.
var twin: Highway; var job := -1; var job_k := -1; var plan := {}; var pieces: Array[Callable] = []

func update(s: float): build(int(maxf(0.0, s - CHUNK) / CHUNK), int(s / CHUNK), int(s / CHUNK) + AHEAD)
func fill(s: float):  # everything at once, for when nobody is watching
	for k in range(int(maxf(0.0, s - CHUNK) / CHUNK), int(s / CHUNK) + AHEAD): if not chunks.has(k): _chunk(k)
func build(from: int, here: int, to: int):  # call every frame: chunks from..to-1 should exist, and the car is in chunk `here`
	for k in chunks.keys():
		if k >= from: continue
		if k == job_k: pieces.clear()
		chunks[k].queue_free(); chunks.erase(k); break
	if not pieces.is_empty(): pieces.pop_front().call(); return
	if job >= 0:
		if not WorkerThreadPool.is_task_completed(job) and job_k > here + 4: return
		_join(); if job_k >= from and not chunks.has(job_k): _place(job_k, plan)
		return
	for k in range(from, to):
		if chunks.has(k): continue
		if k <= here + 4: _chunk(k); return   # far too late to be polite
		if twin == null: twin = Highway.new()
		_extend((k + 2) * CHUNK + 400.0); twin.px = px.duplicate(); twin.pz = pz.duplicate(); twin.ph = ph.duplicate(); twin.ox = ox; twin.oz = oz   # its own copy, so the two threads never share the path
		job_k = k; plan = {}; job = WorkerThreadPool.add_task(twin._plan.bind(k, plan), false, "road"); return
func _join(): if job >= 0: WorkerThreadPool.wait_for_task_completion(job); job = -1
func _notification(what: int):
	if what == NOTIFICATION_PREDELETE: _join(); if twin: twin.free()

func set_night(on: bool):
	night = on; night_nodes = night_nodes.filter(func(n): return is_instance_valid(n))
	for n in night_nodes: n.visible = on

func _extrude(mb: Mb, base: Vector3, s0: float, prof: Array, uscale: float, seg := 12, mirror := false, col := Color.WHITE):
	var dv := 0.0
	for k in seg:
		var a := s0 + CHUNK * k / seg; var b := s0 + CHUNK * (k + 1) / seg; var ra := at(a, 1) - at(a); var acc := 0.0
		for j in prof.size() - 1:
			var p: Vector3 = prof[j]; var q: Vector3 = prof[j + 1]  # x, height, v coordinate
			var xp := 2 * MEDIAN - p.x if mirror else p.x; var xq := 2 * MEDIAN - q.x if mirror else q.x
			var nn := Vector2(-(q.y - p.y), q.x - p.x).normalized(); var n3 := (ra * (-nn.x if mirror else nn.x) + Vector3.UP * nn.y).normalized()
			mb.quad(at(a, xp, p.y) - base, at(a, xq, q.y) - base, at(b, xq, q.y) - base, at(b, xp, p.y) - base, n3, Vector2(a * uscale, p.z), Vector2(a * uscale, q.z), Vector2(b * uscale, q.z), Vector2(b * uscale, p.z), col, col)

func _chunk(k: int): var p := {}; _plan(k, p); _place(k, p); while not pieces.is_empty(): pieces.pop_front().call()
func _plan(k: int, out: Dictionary):  # runs on the second thread: work out shapes only, no nodes, meshes or materials
	var s0 := k * CHUNK; var base := at(s0)
	var r := RandomNumberGenerator.new(); r.seed = k * 7919 + 13
	var c := city(s0 + 24); var road := Mb.new(); var wall := Mb.new(); var ground := Mb.new(); var steel := Mb.new(); var plain := Mb.new(); var bld := Mb.new(); var ads := Mb.new(); var signs := Mb.new()
	var inst := {}  # kit name -> Array[Transform3D]
	var put := func(n: String, t: Transform3D): t.origin -= base; inst.get_or_add(n, []).append(t)
	# tarmac, both sides
	for q in 12:
		var a := s0 + q * 4.0; var b := a + 4.0; var va := -a / 24.0; var vb := -b / 24.0
		for side in 2:
			var xl := -6.9 if side == 0 else 2 * MEDIAN + 6.9; var xr := EDGE if side == 0 else 2 * MEDIAN - EDGE
			road.quad(at(a, xl) - base, at(a, xr) - base, at(b, xr) - base, at(b, xl) - base, Vector3.UP, Vector2(0, va), Vector2(1, va), Vector2(1, vb), Vector2(0, vb))
			for e in [a, a, b, b]: var h := heading(e); var sg := 1.0 if side == 0 else -1.0; road.tan.append_array([cos(h) * sg, 0.0, sin(h) * sg, sg])
	# median and edge barriers (x, height, v)
	_extrude(wall, base, s0, [Vector3(-7.75, 0, 1), Vector3(-7.62, 0.1, 0.9), Vector3(-7.45, 0.34, 0.7), Vector3(-7.38, 0.92, 0.06), Vector3(-7.22, 0.92, 0), Vector3(-7.15, 0.34, 0.7), Vector3(-6.98, 0.1, 0.9), Vector3(-6.85, 0, 1)], 1 / 12.0)
	for mir in [false, true]:
		if c > 0.5: _extrude(wall, base, s0, [Vector3(EDGE - 0.1, 0, 1), Vector3(EDGE + 0.02, 0.12, 0.88), Vector3(EDGE + 0.16, 0.36, 0.7), Vector3(EDGE + 0.22, 1.0, 0.05), Vector3(EDGE + 0.48, 1.0, 0.0), Vector3(EDGE + 0.5, -0.6, 1)], 1 / 12.0, 12, mir)
		else:
			_extrude(steel, base, s0, [Vector3(EDGE + 0.34, 0.42, 0), Vector3(EDGE + 0.24, 0.49, 0), Vector3(EDGE + 0.33, 0.57, 0), Vector3(EDGE + 0.24, 0.66, 0), Vector3(EDGE + 0.34, 0.74, 0)], 1.0, 12, mir, Color(0.55, 0.54, 0.51))
			for q in 12: var xx: float = EDGE + 0.45; steel.box(_t(base, s0 + q * 4, 2 * MEDIAN - xx if mir else xx, 0.3), Vector3(0.1, 0.85, 0.14), Color(0.42, 0.4, 0.37))
	# ground strips with baked height tint
	var ds := [0.0, 4.0, 10.0, 20.0, 34.0, 50.0, 110.0, 260.0]
	for left in [false, true]:
		for q in 6:
			var a := s0 + q * 8.0; var b := a + 8.0
			for j in ds.size() - 1:
				var x0: float = EDGE + ds[j]; var x1: float = EDGE + ds[j + 1]
				if left: x0 = 2 * MEDIAN - x0; x1 = 2 * MEDIAN - x1
				var p0 := at(a, x0, ground_h(a, ds[j], left)) - base; var p1 := at(a, x1, ground_h(a, ds[j + 1], left)) - base; var p2 := at(b, x1, ground_h(b, ds[j + 1], left)) - base; var p3 := at(b, x0, ground_h(b, ds[j], left)) - base
				var nn := (p1 - p0).cross(p3 - p0).normalized(); if nn.y < 0: nn = -nn
				var dry := Color(1.0, 0.93, 0.84) * (0.84 + 0.1 * sin(a * 0.21 + j)); dry.a = 1
				ground.quad(p0, p1, p2, p3, nn, Vector2(x0, -a) / 13.0, Vector2(x1, -a) / 13.0, Vector2(x1, -b) / 13.0, Vector2(x0, -b) / 13.0, dry, dry)
	# roadside
	for left in [false, true]:
		var X := func(d: float) -> float: return 2 * MEDIAN - EDGE - d if left else EDGE + d
		var hl := hills(s0 + 24, left)
		if hl < 0.25:
			for q in 3: if r.randf() < (0.9 if c < 0.5 else 0.45): var s := s0 + q * 16 + r.randf() * 3; var d := 5.0 + r.randf() * 1.5; put.call("palm%d" % r.randi_range(0, 2), frame(s, X.call(d), ground_h(s, d, left), r.randf() * TAU).scaled_local(Vector3.ONE * r.randf_range(0.85, 1.15)))
			for q in 2: if r.randf() < 0.45: var s := s0 + r.randf() * 48; var d := 12.0 + r.randf() * 26; put.call("palm%d" % r.randi_range(0, 2), frame(s, X.call(d), ground_h(s, d, left), r.randf() * TAU))
		elif not left: 
			put.call("pole", frame(s0 + 20, X.call(7.0), ground_h(s0 + 20, 7.0, left) - 0.3))
		for q in int(4 + 8 * (1.0 - c)): var s := s0 + r.randf() * 48; var d := 3.0 + pow(r.randf(), 1.6) * 40; put.call("shrub", frame(s, X.call(d), ground_h(s, d, left) - 0.25, r.randf() * TAU).scaled_local(Vector3(1.3, r.randf_range(0.5, 1.3), 1.3)))
		for q in int(26 - 16 * c): var s := s0 + r.randf() * 48; var d := 0.9 + pow(r.randf(), 1.8) * 16; put.call("grass", frame(s, X.call(d), ground_h(s, d, left) - 0.06, r.randf() * TAU).scaled_local(Vector3.ONE * r.randf_range(0.55, 1.15)))
		# buildings: near row low, back row tall
		if hl < 0.35:
			var s := s0 + 2.0
			while s < s0 + CHUNK - 8:
				var bays := r.randi_range(3, 7); var w := bays * BAY
				if r.randf() < 0.45 + 0.5 * c: _building(bld, plain, base, r, s + w / 2, X, left, 12.0 + r.randf() * 9, bays, r.randi_range(1, 3) + int(c * r.randi_range(0, 5)))
				s += w + 2.0 + r.randf() * 8
			if r.randf() < 0.3 + 0.7 * c: _building(bld, plain, base, r, s0 + 24, X, left, 52.0 + r.randf() * 30, r.randi_range(5, 8), 5 + int(c * r.randi_range(4, 17)))
	# landmarks
	if k % 4 == 1: put.call("lamp", frame(s0 + 0.0, MEDIAN))
	if k % 4 != 1: put.call("lamp", frame(s0, MEDIAN))
	for q in [-3.0, 3.0]:
		put.call("glow", frame(s0, MEDIAN + q, 10.0))
	if has_gantry(k): _gantry(steel, signs, base, s0 + 30)
	if has_overpass(k): _overpass(wall, steel, base, s0 + 24)
	if k % 5 == 2 and hills(s0, false) < 0.6: _billboard(steel, ads, base, r, s0 + 12, false)
	if k % 7 == 5 and hills(s0, true) < 0.6: _billboard(steel, ads, base, r, s0 + 30, true)
	out.far = [[road, "road"], [ground, "ground"]]; out.near = [[wall, "wall"], [steel, "steel"], [plain, "plain"], [bld, "building"], [ads, "ads"], [signs, "signs"]]; out.many = {}
	for n in inst:
		var f := PackedFloat32Array()
		for t: Transform3D in inst[n]: f.append_array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
		out.many[n] = f

func _place(k: int, p: Dictionary):
	var node := Node3D.new(); node.position = at(k * CHUNK); add_child(node); chunks[k] = node
	for part in ["far", "near"]:
		var mesh := ArrayMesh.new(); var i := MeshInstance3D.new(); if part == "far": i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for l in p[part]: if not l[0].v.is_empty(): pieces.append(func(): l[0].commit(mesh, mats[l[1]]))
		pieces.append(func(): i.mesh = mesh; node.add_child(i))
	pieces.append(func():
		for n in p.many:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = kit[n]; mm.instance_count = p.many[n].size() / 12; mm.buffer = p.many[n]
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; node.add_child(mi)
			if n == "grass": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 130
			if n == "glow": mi.visible = night; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; night_nodes.append(mi)
		if night_nodes.size() > 80: night_nodes = night_nodes.filter(func(q): return is_instance_valid(q)))

func _t(base: Vector3, s: float, x: float, h: float, yaw := 0.0) -> Transform3D:
	var t := frame(s, x, h, yaw); t.basis = Basis(Vector3.UP, -heading(s) - yaw); t.origin -= base; return t

func _building(b: Mb, plain: Mb, base: Vector3, r: RandomNumberGenerator, s: float, X: Callable, left: bool, d: float, bays: int, floors: int):
	var depth := r.randi_range(3, 6); var w := bays * BAY; var dp := depth * BAY
	var t := _t(base, s, X.call(d + dp / 2), ground_h(s, d, left) - 1.0); var face := -1.0 if not left else 1.0
	var q := r.randi_range(0, 7); var cell := Vector2(q % 4, q / 4) * Vector2(0.25, 0.5); var tint := Color.WHITE * r.randf_range(0.86, 1.1); tint.a = 1; var low := tint * 0.62; low.a = 1
	var fl := 0
	while fl < floors:
		var nf: int = min(8, floors - fl); var y0 := fl * FLOOR; var y1 := (fl + nf) * FLOOR; var v1 := cell.y + 0.5 * nf / 8.0 - 0.001; var v0 := cell.y + 0.001
		var cb := low if fl == 0 else tint
		for sd in 3:  # 0 faces the road, 1 and 2 are the ends
			var n := Vector3(face, 0, 0) if sd == 0 else Vector3(0, 0, 1 if sd == 1 else -1); var cnt := bays if sd == 0 else depth; var off: float = (r.randi_range(0, 8 - cnt)) / 8.0 * 0.25; var u0 := cell.x + off + 0.0008; var u1 := cell.x + off + 0.25 * cnt / 8.0 - 0.0008
			var half := n * (dp / 2 if sd == 0 else w / 2); var ax := n.cross(Vector3.UP) * (w / 2 if sd == 0 else dp / 2)
			b.quad(t * (half - ax + Vector3.UP * y0), t * (half + ax + Vector3.UP * y0), t * (half + ax + Vector3.UP * y1), t * (half - ax + Vector3.UP * y1), t.basis * n, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0), cb, tint)
		fl += nf
	var H := floors * FLOOR; var roof := Color(0.43, 0.40, 0.35)
	plain.box(t.translated_local(Vector3(0, H + 0.25, 0)), Vector3(dp + 0.5, 0.6, w + 0.5), roof)
	plain.box(t.translated_local(Vector3(r.randf_range(-1, 1) * dp * 0.2, H + 1.5, r.randf_range(-1, 1) * w * 0.25)), Vector3(3.2, 2.2, 3.8), roof * 0.85 + Color(0, 0, 0, 0.15))
	if floors > 4 and r.randf() < 0.5:
		var o := t * Vector3(0, H, w * 0.22)
		for e in 4: plain.box(Transform3D(Basis(), o + Vector3(1.0 if e % 2 else -1.0, 1.3, 1.0 if e > 1 else -1.0)), Vector3(0.14, 2.6, 0.14), Color(0.25, 0.2, 0.16))
		plain.tube([o + Vector3.UP * 2.5, o + Vector3.UP * 5.3, o + Vector3.UP * 6.5], [1.6, 1.6, 0.05], 9, Color(0.36, 0.25, 0.18))

func _gantry(steel: Mb, signs: Mb, base: Vector3, s: float):
	var g := Color(0.5, 0.49, 0.45); var t := _t(base, s, 0.85, 0)
	for x in [-7.9, 8.3]: steel.box(t.translated_local(Vector3(x, 3.9, 0)), Vector3(0.34, 7.8, 0.34), g)
	for y in [6.5, 7.6]: for z in [-0.35, 0.35]: steel.box(t.translated_local(Vector3(0.2, y, z)), Vector3(16.4, 0.12, 0.12), g)
	for q in 16: steel.box(t.translated_local(Vector3(-7.4 + q, 7.05, 0.35)) * Transform3D(Basis(Vector3.BACK, 0.75 if q % 2 else -0.75), Vector3.ZERO), Vector3(0.07, 1.45, 0.07), g)
	for q in 2:
		var c := t * Vector3(-3.6 + q * 7.4, 7.0, 0.52); var ax := t.basis.x * 3.3; var up := Vector3.UP * 1.25
		signs.quad(c - ax - up, c + ax - up, c + ax + up, c - ax + up, t.basis.z, Vector2(0, 0.5 + q * 0.5), Vector2(1, 0.5 + q * 0.5), Vector2(1, q * 0.5), Vector2(0, q * 0.5))
		steel.box(t.translated_local(Vector3(-3.6 + q * 7.4, 7.0, 0.44)), Vector3(6.7, 2.6, 0.08), Color(0.3, 0.3, 0.28))

func _overpass(wall: Mb, steel: Mb, base: Vector3, s: float):
	var t := _t(base, s, MEDIAN, 0); var shade := Color(0.93, 0.91, 0.87)
	wall.box(t.translated_local(Vector3(0, 6.9, 0)), Vector3(130, 1.3, 11), shade, 1 / 12.0)
	for z in [-5.4, 5.4]: wall.box(t.translated_local(Vector3(0, 8.0, z)), Vector3(130, 1.0, 0.3), Color.WHITE, 1 / 12.0)
	for x in [0.0, -19.0, 19.0]:
		for z in [-3.2, 3.2]: wall.box(t.translated_local(Vector3(x, 3.1, z)), Vector3(0.75, 6.4, 1.1), shade, 1 / 6.0)
	for x in [-44.0, 44.0]: wall.box(t.translated_local(Vector3(x, 2.2, 0)), Vector3(30, 8.2, 10.6), shade, 1 / 12.0)

func _billboard(steel: Mb, ads: Mb, base: Vector3, r: RandomNumberGenerator, s: float, left: bool):
	var d := 9.5; var x := 2 * MEDIAN - EDGE - d if left else EDGE + d; var t := _t(base, s, x, ground_h(s, d, left), 0.30 if left else -0.30); var g := Color(0.33, 0.30, 0.27)
	for q in [-3.6, 3.6]: steel.box(t.translated_local(Vector3(q, 3.5, 0)), Vector3(0.34, 7.4, 0.34), g)
	steel.box(t.translated_local(Vector3(0, 9.9, -0.12)), Vector3(12.5, 6.4, 0.2), g); steel.box(t.translated_local(Vector3(0, 6.5, 0.7)), Vector3(12.5, 0.1, 1.2), g)
	var q := r.randi_range(0, 5); var u := Vector2(q % 2, q / 2) * Vector2(0.5, 1 / 3.0); var c := t * Vector3(0, 9.9, 0.02); var ax := t.basis.x * 6.0; var up := Vector3.UP * 3.0
	ads.quad(c - ax - up, c + ax - up, c + ax + up, c - ax + up, t.basis.z, u + Vector2(0.002, 0.331), u + Vector2(0.498, 0.331), u + Vector2(0.498, 0.002), u + Vector2(0.002, 0.002))
