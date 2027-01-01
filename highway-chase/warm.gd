class_name Warmup extends CanvasLayer
## Gets everything ready behind a cover, so that nothing has to be prepared in the middle of a chase.
## The graphics driver builds a separate program for every kind of material, and again for each mix of lights that falls on
## it. Godot only asks for one when it is first seen, which used to freeze the picture as the chase began. So this shows one
## speck of every material in every mix of light, far below the road. The first start after an update takes a few seconds,
## then the phone or PC remembers the programs. It finds the materials by itself: new cars, effects and scenery need nothing here.

const DEEP := Vector3(0, -400, 0)
static var done := false; static var kept := []   # what a new chase would otherwise load from disk again

var g; var cover := Control.new(); var share := 0.0; var age := 0.0; var gone := false
var omni := OmniLight3D.new(); var spot := SpotLight3D.new(); var eye := Camera3D.new(); var batch := 4

func run(game):
	g = game; layer = 10; g.power.ready_helicopter()
	if done or DisplayServer.get_name() == "headless": queue_free(); return
	cover.set_anchors_preset(Control.PRESET_FULL_RECT); cover.mouse_filter = Control.MOUSE_FILTER_STOP; cover.draw.connect(_draw_cover); add_child(cover)
	for n in [eye, omni, spot]: n.position = DEEP; g.add_child(n)
	omni.omni_range = 30; spot.spot_range = 30; spot.spot_angle = 60; eye.far = 30; eye.make_current()
	var specks := _specks(); print_verbose("Warmup: %d kinds" % specks.size()); var look: int = g.look; var looks: int = g.LOOKS.size(); var phone := OS.has_feature("mobile"); var total: float = specks.size() * (4 * looks + int(phone)); var n := 0
	g.hud.visible = true; g.gfx.preparing = true
	for l in looks:
		g.set_look(posmod(look - l - 1, looks))   # ends with the look in use
		for mix in 4:
			omni.visible = mix & 1; spot.visible = mix & 2
			n = await _show(specks, n, total)
			if l == 0 and mix == 0: g.hud.visible = false
	if phone and g.gfx.sun.shadow_enabled:   # the cheaper shadows that gfx.gd falls back to on a slow phone
		omni.visible = false; spot.visible = false; var sun: DirectionalLight3D = g.gfx.sun; var was := sun.directional_shadow_mode
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; await _show(specks, n, total); sun.directional_shadow_mode = was
	for s in specks: s.queue_free()
	_keep()
	done = true; g.cam.make_current(); for o in [eye, omni, spot]: o.queue_free()
	g.gfx.preparing = false; gone = true; cover.mouse_filter = Control.MOUSE_FILTER_IGNORE; var t := create_tween(); t.tween_property(cover, "modulate:a", 0.0, 0.35); t.tween_callback(queue_free)

func _show(specks: Array, n: int, total: float) -> int:  # a few at a time, so the bar keeps moving however slow the driver is
	var k := 0
	while k < specks.size():
		var some := specks.slice(k, k + batch); k += batch; n += some.size()
		for s in some: s.visible = true
		var t := Time.get_ticks_msec(); await get_tree().process_frame; var ms := Time.get_ticks_msec() - t
		for s in some: s.visible = false
		batch = clampi(batch * 2 if ms < 40 else batch / 2 if ms > 120 else batch, 1, 64); share = n / total; cover.queue_redraw()
	return n

func _specks() -> Array:  # the real meshes, shrunk, because a driver may also prepare for how the corners are stored
	var kinds := {}; var out := []; var bit := Highway.Mb.new(); bit.quad(Vector3.ZERO, Vector3.RIGHT, Vector3.ONE, Vector3.UP, Vector3.BACK, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
	for n: GeometryInstance3D in g.find_children("*", "GeometryInstance3D", true, false):
		if n is MultiMeshInstance3D: _kind(kinds, n.multimesh.mesh, n.material_override, n.multimesh, n.cast_shadow)
		elif n is MeshInstance3D: _kind(kinds, n.mesh, n.material_override, null, n.cast_shadow)
	for m in g.road.mats.values(): var one := ArrayMesh.new(); bit.commit(one, m); _kind(kinds, one, null, null, 1)   # scenery that is not near the start
	var crowd := MultiMesh.new(); for mesh in g.road.kit.values(): _kind(kinds, mesh, null, crowd, 1)
	for q in kinds.values():
		var i: GeometryInstance3D; var box: AABB = q[0].get_aabb()
		if q[2]: i = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = q[2].use_colors; mm.use_custom_data = q[2].use_custom_data; mm.mesh = q[0]; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D()); i.multimesh = mm
		else: i = MeshInstance3D.new(); i.mesh = q[0]
		i.material_override = q[1]; i.cast_shadow = q[3]; i.visible = false; var size := 0.15 / maxf(0.01, box.get_longest_axis_size()); i.scale = Vector3.ONE * size
		i.position = DEEP + Vector3(out.size() % 10 * 0.25 - 1.1, out.size() / 10 * 0.25 - 1.1, -5) - box.get_center() * size; g.add_child(i); out.append(i)
	return out
func _kind(kinds: Dictionary, mesh: Mesh, over: Material, many: MultiMesh, shadow: int):  # things that are drawn with the same program count as one
	var key := "%s %s " % [shadow, [many.use_colors, many.use_custom_data] if many else ""]
	for k in mesh.get_surface_count():
		var m := over if over else mesh.surface_get_material(k); key += "|%s " % (mesh.surface_get_format(k) if mesh is ArrayMesh else mesh.get_class())
		if m is ShaderMaterial: key += str(m.shader.get_instance_id())
		elif m:
			for p in m.get_property_list():
				if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT, TYPE_OBJECT]: var v = m.get(p.name); key += "%s," % (v != null if p.type == TYPE_OBJECT else v)
	if not kinds.has(key): kinds[key] = [mesh, over, many, shadow]

func _keep():
	for k in Car.SPEC: for p in ["%s.glb", "%s_albedo.png", "%s_mrm.png"]: kept.append(load("res://models/" + p % k))
	for n in g.find_children("*", "", true, false):
		if n is GeometryInstance3D and n.material_override: kept.append(n.material_override)
		elif "stream" in n and n.stream: kept.append(n.stream)
	kept.append_array(g.road.mats.values()); kept.append_array([g.gfx.sky_mat, g.gfx.grade])

func _process(dt: float): age += dt; cover.queue_redraw()
func _draw_cover():
	var z := cover.size; var hud = g.hud
	if not gone:  # the letters and figures of the chase display, drawn under the cover so that they are ready too
		for f in [[hud.big, 88, "0123456789"], [hud.big, 32, "0123456789 m aheadrightonthembehindyou"], [hud.big, 66, "ABCDEFGHIKLMNOPRSTUWY!"], [hud.bold, 31, "Dragyourthumbtosteerulldownbakwilesdi"]]: cover.draw_string(f[0], Vector2(0, 100), f[2], HORIZONTAL_ALIGNMENT_LEFT, -1, f[1])
	cover.draw_rect(Rect2(Vector2.ZERO, z), Color(0.04, 0.03, 0.03))
	if age < 0.6 and not gone: return   # most starts are over before there is anything worth reading
	var w := z.x * 0.5; var at := Vector2((z.x - w) / 2, z.y * 0.52); var c := Color(Signs.CREAM, clampf((age - 0.6) * 4, 0, 1))
	Signs.text(cover, at + Vector2(0, -24), "Getting the road ready", Signs.fit("Getting the road ready", z.x * 0.05, w), c, null, HORIZONTAL_ALIGNMENT_CENTER, w)
	Signs.plate(cover, Rect2(at, Vector2(w, 12)), Color(c, 0.18 * c.a), 6); if share > 0.03: Signs.plate(cover, Rect2(at, Vector2(w * share, 12)), Color(Signs.YELLOW, c.a), 6)
