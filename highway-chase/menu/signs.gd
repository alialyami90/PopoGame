class_name Signs
## Drawing kit for the menu. Everything is made like American road signs: green boards to go somewhere,
## one yellow board for the main action, yellow diamonds for power-ups. All sizes come in as final pixels.

const GREEN := Color("0f5640"); const GREEN_DOWN := Color("0a3e2e"); const GREEN_OFF := Color("24362f")
const CREAM := Color("f4ebd2"); const YELLOW := Color("f4b834"); const YELLOW_DOWN := Color("d39a1f"); const INK := Color("17140f")
const RUST := Color("cc5c29"); const ALUMINIUM := Color("8d9189")

static var sign_font: Font = load("res://fonts/Barlow-SemiBold.ttf")
static var text_font: Font = load("res://fonts/Barlow-Medium.ttf")
static var title_font: Font = load("res://fonts/BarlowCondensed-BlackItalic.ttf")
static var number_font: Font = load("res://fonts/BarlowCondensed-Bold.ttf")

static func plate(ci: CanvasItem, r: Rect2, c: Color, radius: float, shadow := 0.0):
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(int(radius)); s.corner_detail = 10; s.anti_aliasing_size = 0.8
	if shadow > 0: s.shadow_color = Color(0, 0, 0, 0.34); s.shadow_size = int(shadow); s.shadow_offset = Vector2(0, shadow * 0.45)
	ci.draw_style_box(s, r)
static func ring(ci: CanvasItem, r: Rect2, c: Color, radius: float, w: float):
	var s := StyleBoxFlat.new(); s.draw_center = false; s.border_color = c; s.set_border_width_all(maxi(1, int(round(w)))); s.set_corner_radius_all(int(radius)); s.corner_detail = 10; s.anti_aliasing_size = 0.8; ci.draw_style_box(s, r)
static func board(ci: CanvasItem, r: Rect2, c: Color, line: Color, u: float):  # a sign with its inset border
	plate(ci, r, c, 24 * u, 14 * u); ring(ci, r.grow(-7 * u), line, 18 * u, 3.5 * u)

static func text(ci: CanvasItem, p: Vector2, t: String, size: float, c: Color, f: Font = null, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, shade := 0.0):
	f = f if f else sign_font; var z := int(round(size))
	if shade >= 0.5: ci.draw_string_outline(f, p, t, al, w, z, int(size * 0.28), Color(0.07, 0.05, 0.05, 0.42))   # small words over a busy scene
	if shade > 0: ci.draw_string(f, p + Vector2(0, size * 0.035), t, al, w, z, Color(0, 0, 0, shade))
	ci.draw_string(f, p, t, al, w, z, c)
static func width(t: String, size: float, f: Font = null) -> float: return (f if f else sign_font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size))).x
static func fit(t: String, size: float, w: float, f: Font = null) -> float: return size * minf(1.0, w / maxf(1.0, width(t, size, f)))

# ---------------------------------------------------------------- small icons, centred on p, r = half height
static func arrow(ci: CanvasItem, p: Vector2, r: float, c: Color, left := false):
	var d := -1.0 if left else 1.0; var w := r * 0.36
	ci.draw_line(p + Vector2(-r * d, 0), p + Vector2(r * 0.8 * d, 0), c, w, true); ci.draw_polyline(PackedVector2Array([p + Vector2(r * 0.15 * d, -r * 0.8), p + Vector2(r * 0.95 * d, 0), p + Vector2(r * 0.15 * d, r * 0.8)]), c, w, true)
static func lock(ci: CanvasItem, p: Vector2, r: float, c: Color):
	plate(ci, Rect2(p.x - r * 0.72, p.y - r * 0.15, r * 1.44, r * 1.1), c, r * 0.2); ci.draw_arc(p + Vector2(0, -r * 0.2), r * 0.46, PI, TAU, 16, c, r * 0.26, true)
static func coin(ci: CanvasItem, p: Vector2, r: float, ink := INK):
	ci.draw_circle(p, r, YELLOW, true, -1, true); ci.draw_arc(p, r * 0.80, 0, TAU, 32, ink, r * 0.10, true); var s := PackedVector2Array()
	for k in 10: s.append(p + Vector2.UP.rotated(k * PI / 5) * r * (0.56 if k % 2 == 0 else 0.25))
	ci.draw_colored_polygon(s, ink)
static func gear(ci: CanvasItem, p: Vector2, r: float, c: Color):
	for k in 8: var d := Vector2.UP.rotated(k * PI / 4); ci.draw_line(p + d * r * 0.55, p + d * r, c, r * 0.34, true)
	ci.draw_arc(p, r * 0.55, 0, TAU, 32, c, r * 0.36, true)
static func tick(ci: CanvasItem, p: Vector2, r: float, c: Color): ci.draw_polyline(PackedVector2Array([p + Vector2(-r * 0.8, 0), p + Vector2(-r * 0.2, r * 0.6), p + Vector2(r * 0.85, -r * 0.65)]), c, r * 0.36, true)

# ---------------------------------------------------------------- power-up diamonds
static func diamond(ci: CanvasItem, p: Vector2, r: float, id: String, state: String, chosen: bool):
	var face: Color = YELLOW if state == "owned" else ALUMINIUM if state == "locked" else Color("59605a"); var ink: Color = INK if state != "soon" else Color(INK, 0.75); var e := r * 1.30
	if chosen: ci.draw_set_transform(p, PI / 4); ring(ci, Rect2(-e / 2, -e / 2, e, e).grow(r * 0.13), CREAM, r * 0.26, r * 0.07)
	ci.draw_set_transform(p, PI / 4); plate(ci, Rect2(-e / 2, -e / 2, e, e), face, r * 0.16); ring(ci, Rect2(-e / 2, -e / 2, e, e).grow(-r * 0.055), ink, r * 0.12, r * 0.04)
	picture(ci, Transform2D(0, Vector2(r, r), 0, p), id, ink, face); ci.draw_set_transform_matrix(Transform2D())
static func _car(ci: CanvasItem, base: Transform2D, at: Vector2, turn: float, c: Color, face: Color, size := 1.0, police := false):  # seen from above
	ci.draw_set_transform_matrix(base * Transform2D(turn, Vector2(size, size), 0, at)); var q := func(x, y, w, h, k): ci.draw_rect(Rect2(x - w / 2, y - h / 2, w, h), k)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.10, -0.27), Vector2(0.10, -0.27), Vector2(0.14, -0.22), Vector2(0.14, 0.23), Vector2(0.11, 0.27), Vector2(-0.11, 0.27), Vector2(-0.14, 0.23), Vector2(-0.14, -0.22)]), c)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.105, -0.10), Vector2(0.105, -0.10), Vector2(0.08, -0.03), Vector2(-0.08, -0.03)]), face); ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.08, 0.13), Vector2(0.08, 0.13), Vector2(0.10, 0.18), Vector2(-0.10, 0.18)]), face)
	if police: q.call(0, 0.05, 0.20, 0.045, face)
static func picture(ci: CanvasItem, b: Transform2D, id: String, c: Color, face: Color):
	match id:
		"pit":
			_car(ci, b, Vector2(-0.19, 0.25), 0.16, c, face, 1.0, true); _car(ci, b, Vector2(0.10, -0.20), 0.85, c, face)
			ci.draw_set_transform_matrix(b); ci.draw_arc(Vector2(0.10, -0.20), 0.40, -0.25, 1.15, 16, c, 0.055); ci.draw_colored_polygon(PackedVector2Array([Vector2(0.155, 0.19), Vector2(0.33, 0.05), Vector2(0.36, 0.25)]), c)
		"spikes":
			_car(ci, b, Vector2(0, -0.28), 0, c, face, 1.05); ci.draw_set_transform_matrix(b)
			for k in 7: var x := -0.42 + k * 0.14; ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 0.065, 0.28), Vector2(x, 0.10), Vector2(x + 0.065, 0.28)]), c)
			ci.draw_rect(Rect2(-0.50, 0.28, 1.0, 0.055), c)
		"backup":
			_car(ci, b, Vector2(-0.21, 0.13), 0, c, face, 1.12, true); _car(ci, b, Vector2(0.21, 0.13), 0, c, face, 1.12, true); ci.draw_set_transform_matrix(b)
			for s in [-1.0, 1.0]: ci.draw_polyline(PackedVector2Array([Vector2(s * 0.21 - 0.10, -0.28), Vector2(s * 0.21, -0.37), Vector2(s * 0.21 + 0.10, -0.28)]), c, 0.06)
		"helicopter":
			ci.draw_set_transform_matrix(b); ci.draw_rect(Rect2(-0.52, -0.33, 0.92, 0.05), c); ci.draw_rect(Rect2(-0.09, -0.31, 0.06, 0.14), c)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.36, 0.02), Vector2(-0.30, -0.12), Vector2(-0.18, -0.19), Vector2(0.06, -0.19), Vector2(0.16, -0.09), Vector2(0.56, -0.11), Vector2(0.56, -0.05), Vector2(0.16, 0.06), Vector2(0.06, 0.15), Vector2(-0.24, 0.15), Vector2(-0.34, 0.11)]), c)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.30, 0.0), Vector2(-0.25, -0.09), Vector2(-0.16, -0.13), Vector2(-0.16, 0.0)]), face); ci.draw_circle(Vector2(0.54, -0.09), 0.095, c); ci.draw_circle(Vector2(0.54, -0.09), 0.045, face)
			ci.draw_rect(Rect2(-0.36, 0.25, 0.50, 0.045), c); for x in [-0.22, 0.0]: ci.draw_rect(Rect2(x - 0.02, 0.13, 0.04, 0.14), c)
		"rammer":
			_car(ci, b, Vector2(0, 0.14), 0, c, face, 1.45, true); ci.draw_set_transform_matrix(b); ci.draw_rect(Rect2(-0.27, -0.37, 0.54, 0.075), c)
			for s in [-1.0, 1.0]: ci.draw_rect(Rect2(s * 0.12 - 0.03, -0.32, 0.06, 0.12), c); ci.draw_rect(Rect2(s * 0.27 - 0.035, -0.37, 0.07, 0.15), c)
		"roadblock":
			_car(ci, b, Vector2(-0.27, -0.10), PI / 2, c, face, 1.0, true); _car(ci, b, Vector2(0.27, -0.10), -PI / 2, c, face, 1.0, true); ci.draw_set_transform_matrix(b); ci.draw_rect(Rect2(-0.36, 0.16, 0.72, 0.13), c)
			for k in 4: var x := -0.30 + k * 0.18; ci.draw_colored_polygon(PackedVector2Array([Vector2(x, 0.27), Vector2(x + 0.06, 0.18), Vector2(x + 0.12, 0.18), Vector2(x + 0.06, 0.27)]), face)
			for s in [-1.0, 1.0]: ci.draw_rect(Rect2(s * 0.26 - 0.025, 0.28, 0.05, 0.13), c)
