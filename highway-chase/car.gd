class_name Car extends Node3D
## One vehicle: loads its model, builds wheels and lights, and keeps its state in road coordinates.

const SPEC := {  # front axle, rear axle, wheel radius, half length, half track
	"police": [1.6, -1.5, 0.345, 2.85, 0.84], "hero": [1.6, -1.5, 0.345, 2.85, 0.84], "sedan": [1.6, -1.5, 0.345, 2.8, 0.84], "wagon": [1.6, -1.5, 0.345, 2.8, 0.84],
	"suspect": [1.5, -1.32, 0.36, 2.65, 0.85], "pickup": [1.62, -1.45, 0.37, 2.7, 0.84], "truck": [2.25, -1.9, 0.45, 3.4, 0.88],
	"hatch": [1.25, -1.16, 0.315, 2.12, 0.79], "family": [1.6, -1.5, 0.345, 2.8, 0.84], "outlaw": [1.62, -1.45, 0.40, 2.75, 0.86], "sport": [1.32, -1.26, 0.335, 2.38, 0.86], "armored": [1.42, -1.34, 0.37, 2.6, 0.88]}
const BOX := {"police": Vector2(0.98, 2.90), "hero": Vector2(0.98, 2.90), "sedan": Vector2(0.98, 2.87), "wagon": Vector2(0.98, 2.87), "suspect": Vector2(0.98, 2.71), "pickup": Vector2(0.97, 2.78), "truck": Vector2(1.12, 3.37),
	"hatch": Vector2(0.93, 2.14), "family": Vector2(0.98, 2.87), "outlaw": Vector2(0.99, 2.84), "sport": Vector2(1.01, 2.42), "armored": Vector2(1.05, 2.62)}  # half width and length of the bodywork, measured from the models
const INK := {"standard": ["1b1a20", "e4dcc8"], "sheriff": ["12301f", "e0d2ab"], "trooper": ["e4dcc8", "e4dcc8"], "unmarked": ["e4d3b4", "e4d3b4"], "bicentennial": ["1d2f63", "7c201c"]}  # arrest marks on the doors and on the boot
const PAINTS := ["b8863a", "7c7f4a", "a88f68", "cfc3a0", "8c4630", "7f98a0", "5b3a30", "7a2f2a", "4e6257", "c8b9a0", "3f4a55", "b56a3a"]

var kind := "sedan"; var s := 0.0; var x := 0.0; var v := 0.0; var vx := 0.0; var yaw := 0.0; var dir := 1.0
var lane := 1; var cruise := 27.0; var half := 2.8; var wobble := 0.0; var twist := 0.0; var box := Vector2(0.98, 2.8); var mass := 1.0; var loose := false; var steer := 0.0
var body := Node3D.new(); var wheels: Array[Node3D] = []; var hubs: Array[Node3D] = []; var mat: ShaderMaterial
var tail_mat := StandardMaterial3D.new(); var head_mat := StandardMaterial3D.new(); var bar: Array[StandardMaterial3D] = []
var glows := {}; var roll := 0.0; var pitch := 0.0; var bounce := 0.0; var bounce_v := 0.0; var spin := 0.0; var last_v := 0.0
var marks: Array[MeshInstance3D] = []
static var hub_mat: StandardMaterial3D; static var tyre_mat: StandardMaterial3D; static var blob_mat: StandardMaterial3D

static func make(k: String, paint := "") -> Car:
	var c := Car.new(); c.kind = k; c._build(paint); return c

func _build(paint: String):
	if hub_mat == null:
		hub_mat = StandardMaterial3D.new(); hub_mat.albedo_color = Color(0.56, 0.55, 0.52); hub_mat.metallic = 0.85; hub_mat.roughness = 0.3
		tyre_mat = StandardMaterial3D.new(); tyre_mat.albedo_color = Color(0.045, 0.043, 0.04); tyre_mat.roughness = 0.9
		blob_mat = StandardMaterial3D.new(); blob_mat.albedo_texture = load("res://textures/blob.png"); blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var src: Node3D = load("res://models/%s.glb" % kind).instantiate(); var sp: Array = SPEC[kind]; half = sp[3]; box = BOX[kind]; mass = 2.2 if kind == "truck" else 1.0; add_child(body)
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/car.gdshader"); mat.set_shader_parameter("albedo_tex", load("res://models/%s_albedo.png" % kind)); mat.set_shader_parameter("mrm_tex", load("res://models/%s_mrm.png" % kind))
	if paint != "": mat.set_shader_parameter("tint", 1.0); mat.set_shader_parameter("paint", Color(paint))
	tail_mat.albedo_color = Color(0.36, 0.02, 0.015); tail_mat.roughness = 0.25; tail_mat.emission_enabled = true; tail_mat.emission = Color(1, 0.06, 0.03); tail_mat.emission_energy_multiplier = 0.1
	head_mat.albedo_color = Color(0.7, 0.69, 0.63); head_mat.roughness = 0.15; head_mat.emission_enabled = true; head_mat.emission = Color(1, 0.9, 0.7); head_mat.emission_energy_multiplier = 0.0
	_part(src, "body", mat, body); for q in [_part(src, "tail", tail_mat, body), _part(src, "head", head_mat, body)]: q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = 260
	for b in [["bar_r", Color(1, 0.04, 0.03)], ["bar_b", Color(0.05, 0.16, 1)]]:
		if src.find_child(b[0]) == null: continue
		var m := StandardMaterial3D.new(); m.albedo_color = b[1] * 0.5; m.albedo_color.a = 1; m.roughness = 0.15; m.emission_enabled = true; m.emission = b[1]; m.emission_energy_multiplier = 0.0; bar.append(m); _part(src, b[0], m, body)
	var tyres := tyre_mat
	if kind == "hero":  # bare steel wheels: tyre and rim colours are on the model's corners
		tyres = StandardMaterial3D.new(); tyres.vertex_color_use_as_albedo = true; tyres.roughness = 0.8
		for n in ["tally_door", "tally_boot"]:
			var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 0.8
			var t := _part(src, n, m, body); t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; t.visible = false; marks.append(t)
	for z in [-sp[0], -sp[1]]:
		for q in [-1.0, 1.0]:
			var piv := Node3D.new(); piv.position = Vector3(q * sp[4], sp[2], z); add_child(piv); var w := Node3D.new(); piv.add_child(w); wheels.append(w)
			var t := _part(src, "tyre", tyres, w); var h := _part(src, "hub", hub_mat, w); hubs.append(h); t.visibility_range_end = 170; h.visibility_range_end = 70; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if q > 0: t.rotation.y = PI; h.rotation.y = PI
	var bl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(2.75, half * 2.35); bl.mesh = pm; bl.material_override = blob_mat; bl.position.y = 0.035; bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(bl)
	var ty := 0.78 if kind != "truck" else 0.72; var tx := 0.68 if kind != "truck" else 0.98
	_glow("tail", Color(1, 0.10, 0.05), 1.3, [Vector3(-tx, ty, half + 0.05), Vector3(tx, ty, half + 0.05)])
	var hy: float = {"sport": 0.50, "armored": 0.55, "outlaw": 0.84, "hatch": 0.64}.get(kind, 0.70)
	_glow("head", Color(1, 0.86, 0.62), 1.8, [Vector3(-0.7, hy, -half - 0.05), Vector3(0.7, hy, -half - 0.05)])
	if bar.size() == 2:
		_glow("red", Color(1, 0.07, 0.05), 2.4, [Vector3(0.385, 1.62, 0.42)]); _glow("blue", Color(0.12, 0.25, 1), 2.4, [Vector3(-0.385, 1.62, 0.42)])
	if kind == "hero": hubs[0].visible = false   # lost long ago
	src.free()

func _part(src: Node, n: String, m: Material, to: Node3D) -> MeshInstance3D:
	var o: MeshInstance3D = src.find_child(n); var i := MeshInstance3D.new(); i.mesh = o.mesh; i.material_override = m; i.layers = 3; to.add_child(i); return i
func wear(id: String, arrests: int):
	## The player's car only: one of its paints (Profile.CARS), and a stroke on the front doors and the boot for every arrest.
	mat.set_shader_parameter("albedo_tex", load("res://models/hero_albedo.png" if id == "standard" else "res://models/skins/%s.png" % id))
	var pic := tally(arrests) if arrests > 0 else null
	for k in 2: marks[k].visible = pic != null; var m: StandardMaterial3D = marks[k].material_override; m.albedo_texture = pic; m.albedo_color = Color(INK[id][k])
static func tally(n: int) -> ImageTexture:
	## Gates of five, painted by hand, in two rows of four. Every 25 arrests become one star.
	var im := Image.create_empty(256, 144, false, Image.FORMAT_RGBA8); im.fill(Color(1, 1, 1, 0)); n = mini(n, 99); var hand := RandomNumberGenerator.new(); hand.seed = 27
	for k in n / 25:
		for q in 5: var c := Vector2(33 + 64 * k, 38); _stroke(im, c + Vector2.UP.rotated(q * TAU * 0.4) * 27, c + Vector2.UP.rotated((q + 1) * TAU * 0.4) * 27, 2.6)
	for k in n % 25:
		var slot := n / 25 + k / 5; var o := Vector2(64 * (slot % 4), 72 * (slot / 4)); var j := Vector2(hand.randf_range(-1.5, 1.5), hand.randf_range(-3, 3)); var lean := hand.randf_range(-2, 2)
		if k % 5 < 4: var x := 14.0 + 12 * (k % 5); _stroke(im, o + j + Vector2(x + lean, 9), o + j + Vector2(x - lean, 62), 3.2)
		else: _stroke(im, o + j + Vector2(5, 54), o + j + Vector2(59, 17), 3.2)
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)
static func _stroke(im: Image, a: Vector2, b: Vector2, wide: float):
	for y in range(maxi(0, int(minf(a.y, b.y) - 4)), mini(im.get_height(), int(maxf(a.y, b.y) + 5))):
		for x in range(maxi(0, int(minf(a.x, b.x) - 4)), mini(im.get_width(), int(maxf(a.x, b.x) + 5))):
			var p := Vector2(x, y); var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)); var e := clampf(wide + 0.5 - d, 0, 1)
			if e > im.get_pixel(x, y).a: im.set_pixel(x, y, Color(1, 1, 1, e))
func _glow(n: String, c: Color, size: float, ps: Array):
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://textures/glow.png"); m.albedo_color = c; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.disable_fog = true
	var nodes := []
	for p in ps: var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * size; q.mesh = qm; q.material_override = m; q.position = p; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.add_child(q); nodes.append(q)
	glows[n] = [m, nodes, c]
func glow(n: String, e: float):
	if not glows.has(n): return
	var g: Array = glows[n]; g[0].albedo_color = Color(g[2], clampf(e, 0, 1))
	for q in g[1]: q.visible = e > 0.01
func lights(dark: float, braking: bool):  # dark 0 = full daylight, 1 = night
	tail_mat.emission_energy_multiplier = 2.6 if braking else 0.12 + 0.9 * dark; glow("tail", (0.75 if braking else 0.42 * dark) * (0.5 + 0.5 * dark)); head_mat.emission_energy_multiplier = 3.0 * dark; glow("head", 0.9 * dark)

func settle(dt: float):  # a knocked car swings round, then its tyres pull it straight again
	twist += (-wobble * 16.0 - twist * 4.5) * dt; wobble = clampf(wobble + twist * dt, -0.7, 0.7)
func place(road: Highway, dt: float):
	## Moves the model to match its state, with soft 1970s suspension.
	var acc: float = clampf((v - last_v) / max(dt, 0.001), -14, 9); last_v = v
	var lat := clampf(v * (steer * 0.5 + yaw * 0.9) * 0.24, -5, 5)
	roll = lerpf(roll, lat * 0.022, 1 - exp(-6 * dt)); pitch = lerpf(pitch, acc * 0.0062, 1 - exp(-5 * dt))
	bounce_v += (-bounce * 90 - bounce_v * 6 + sin(s * 1.05) * v * 0.030 + sin(s * 0.37) * v * 0.02) * dt; bounce += bounce_v * dt
	transform = road.frame(s, x, 0.0, yaw + (PI if dir < 0 else 0.0) + wobble)
	body.transform = Transform3D(Basis.from_euler(Vector3(pitch, 0, roll)), Vector3(0, clampf(bounce, -0.05, 0.07), 0))
	spin = fmod(spin + v / SPEC[kind][2] * dt, TAU)
	for k in 4: wheels[k].rotation.x = -spin; wheels[k].get_parent().rotation.y = -steer * 0.45 if k < 2 else 0.0
