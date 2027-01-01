class_name Border extends Node3D
## The road signs that count down the miles to the state line, and the sign across the road at the line itself.
## Everything is built once, before the chase, and then only placed.

const MILES := [[4.0, "4 MILES"], [3.0, "3 MILES"], [2.0, "2 MILES"], [1.0, "1 MILE"], [0.5, "1/2 MILE"], [0.25, "1/4 MILE"]]
const SIDE := Highway.EDGE + 2.9; const SHOW := 500.0
var g; var posts := []; var gate: Node3D; var line := 0.0; var faces: Array[Label3D] = []; var boards := StandardMaterial3D.new()

func setup(game):
	g = game; boards.albedo_color = Signs.GREEN; boards.roughness = 0.5; boards.emission_enabled = true; boards.emission = Signs.GREEN
	for m in MILES:
		var n := _node(); _panel(n, Vector3(0, 4.3, 0), Vector2(4.6, 2.5)); _text(n, "STATE LINE", Vector3(0, 4.85, 0.1), 0.78); _text(n, m[1], Vector3(0, 3.75, 0.1), 0.98)
		_steel(n, [[Vector3(-1.5, 1.6, -0.1), Vector3(0.16, 3.2, 0.16)], [Vector3(1.5, 1.6, -0.1), Vector3(0.16, 3.2, 0.16)]]); posts.append({node = n, back = m[0] * Rules.MILE})
	gate = _node(); _panel(gate, Vector3(0.9, 7.1, 0), Vector2(12.6, 2.7)); _text(gate, "STATE LINE", Vector3(0.9, 7.1, 0.1), 2.0)
	_steel(gate, [[Vector3(-7.05, 4.2, -0.15), Vector3(0.36, 8.4, 0.36)], [Vector3(9.15, 4.2, -0.15), Vector3(0.36, 8.4, 0.36)], [Vector3(1.05, 8.25, -0.15), Vector3(16.4, 0.16, 0.16)], [Vector3(1.05, 6.0, -0.15), Vector3(16.4, 0.16, 0.16)]])
	var paint := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(15.2, 1.1); paint.mesh = pm; paint.position = Vector3(0.9, 0.03, 0); paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.72, 0.70, 0.64); white.roughness = 0.7; paint.material_override = white; gate.add_child(paint)
func _node() -> Node3D: var n := Node3D.new(); n.visible = false; add_child(n); return n
func _panel(n: Node3D, at: Vector3, size: Vector2):
	for k in 2:   # a cream edge behind the green face
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(size.x + 0.16 * (1 - k), size.y + 0.16 * (1 - k), 0.05); m.mesh = b; m.position = at + Vector3(0, 0, 0.02 + 0.03 * k)
		if k == 1: m.material_override = boards
		else: var c := StandardMaterial3D.new(); c.albedo_color = Signs.CREAM; c.roughness = 0.5; m.material_override = c
		n.add_child(m)
func _text(n: Node3D, t: String, at: Vector3, high: float):
	var l := Label3D.new(); l.text = t; l.font = Signs.sign_font; l.font_size = 96; l.outline_size = 0; l.pixel_size = high / 96.0; l.modulate = Signs.CREAM; l.position = at; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; n.add_child(l); faces.append(l)
func _steel(n: Node3D, parts: Array):
	var mb := Highway.Mb.new()
	for p in parts: mb.box(Transform3D(Basis(), p[0]), p[1], Color(0.5, 0.49, 0.45))
	var am := ArrayMesh.new(); mb.commit(am, g.road.mats.steel); var m := MeshInstance3D.new(); m.mesh = am; n.add_child(m)

static func clear_spot(s: float) -> float:   # the line needs a stretch with no bridge or other sign across the road
	var k := int(s / Highway.CHUNK)
	while range(k - 1, k + 2).any(func(q): return Highway.has_gantry(q) or Highway.has_overpass(q)): k += 1
	return (k + 0.5) * Highway.CHUNK
func lay(at: float): line = at
func step():
	var dark: float = g.gfx.L.dark; boards.emission_energy_multiplier = 0.05 + 0.30 * dark
	for l in faces: l.modulate = Signs.CREAM * (0.92 - 0.25 * dark); l.modulate.a = 1.0
	for p in posts: _put(p.node, line - p.back, SIDE)
	_put(gate, line, 0.0)
func _put(n: Node3D, s: float, x: float):
	n.visible = line > 0.0 and s > g.me.s - 30.0 and s < g.me.s + SHOW and s > 200.0
	if n.visible: var t: Transform3D = g.road.frame(s, x); n.transform = Transform3D(Basis(Vector3.UP, -g.road.heading(s)), t.origin)
