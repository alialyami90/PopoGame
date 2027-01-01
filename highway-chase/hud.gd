extends Control
## Minimal heads-up display for portrait: everything to read sits along the top, clear of the thumb.
var g; var big: Font = load("res://fonts/BarlowCondensed-SemiBoldItalic.ttf"); var bold: Font = load("res://fonts/BarlowCondensed-Bold.ttf")
const CREAM := Color(0.95, 0.91, 0.80); const INK := Color(0.08, 0.07, 0.06, 0.55)
func _process(_d): queue_redraw()
func label(p: Vector2, t: String, size: int, c := CREAM, f: Font = null, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	f = f if f else bold; draw_string(f, p + Vector2(1.5, 2), t, al, w, size, Color(0, 0, 0, 0.5 * c.a)); draw_string(f, p, t, al, w, size, c)
func meter(p: Vector2, w: float, t: String, f: float, c: Color):
	label(p + Vector2(0, -9), t, 26); draw_rect(Rect2(p, Vector2(w, 14)), INK); draw_rect(Rect2(p + Vector2(2, 2), Vector2((w - 4) * clampf(f, 0, 1), 10)), c)
func top() -> float:  # below the notch or camera hole
	if not OS.has_feature("mobile"): return 20.0
	return 20.0 + DisplayServer.get_display_safe_area().position.y * size.y / maxf(1, get_window().size.y)
## The top right corner is kept free for the pause button.
func pause_box() -> Rect2: return Rect2(size.x - 112, top() - 8, 104, 104)
# the two look switches are for choosing the graphics; drawing and tapping share these boxes
func look_box() -> Rect2: return Rect2(size.x - 276, top() + 116, 276, 48)
func filter_box() -> Rect2: return Rect2(size.x - 276, top() + 164, 276, 48)
func tap(p: Vector2) -> bool:
	if g.clean: return false
	if look_box().has_point(p): g.set_look(g.look + 1)
	elif filter_box().has_point(p): g.retro = not g.retro; g.set_look(g.look)
	else: return false
	return true
func _mine(m: float, y: float, r: Rules):   # the player's own side: health, the bill once there is one, and the state line
	var weak := r.health < 0.3; var c := Color("7fa9b8").lerp(Color("ff6a3c"), 1.0 if weak and fmod(g.time, 0.5) < 0.25 else r.ached * 0.8)
	meter(Vector2(m, y + 88), 290, "YOUR CAR", r.health, c); var low := 144.0
	if r.bill > 0:
		meter(Vector2(m, y + 140), 290, "DAMAGE", r.bill / g.wanted.budget, Color("f4b834").lerp(Color("ff6a3c"), smoothstep(0.6, 0.9, r.bill / g.wanted.budget))); low = 196.0
		label(Vector2(m, y + 131), "$" + _commas(r.bill), 26, CREAM.lerp(Color("ff6a3c"), r.billed), bold, HORIZONTAL_ALIGNMENT_RIGHT, 290)
	if r.over == "" and not g.busted: label(Vector2(m, y + low + 36), "%.1f mi to the state line" % maxf(0.1, r.left / Rules.MILE), 27, CREAM if r.left > Rules.MILE / 2 else Color("ff6a3c"), bold)
static func _commas(n: float) -> String: var s := str(int(n)); return s if s.length() < 4 else s.left(-3) + "," + s.right(3)
func _draw():
	if g == null or g.clean: return
	var W := size.x; var H := size.y; var m: float = max(30.0, W * 0.042); var y := top(); var right := HORIZONTAL_ALIGNMENT_RIGHT
	var r: Rules = g.rules; var read: bool = g.report.showing(); var low := 86.0   # while the police report is up it has the top left to itself
	if not read:
		meter(Vector2(m, y + 36), 290, "SUSPECT", 1.0 - g.damage, Color(0.80, 0.36, 0.16))
		for k in 6: Report.star(self, Vector2(m + 290 - (5.5 - k) * 25, y + 17), 10, Color("f4b834") if k < g.wanted.stars else Color(CREAM, 0.35), k < g.wanted.stars)
		if r.on: _mine(m, y, r); low = 196.0 if r.bill > 0 else 144.0
	if not g.busted and not read and r.over == "": label(Vector2(m, y + low), ("%d m ahead" % int(g.sus.s - g.me.s - 5)) if g.sus.s - g.me.s > 9 else "right on them" if g.sus.s > g.me.s - 9 else "behind you", 32, CREAM if r.losing() == 0.0 else Color("ff6a3c"), big)
	label(Vector2(W - 380, y + 70), "%d" % int(g.me.v * 2.237), 88, CREAM, big, right, 205); label(Vector2(W - 168, y + 69), "MPH", 27)
	if not read: label(look_box().position + Vector2(0, 33), "LOOK: " + g.LOOKS[g.look].name, 23, Color(CREAM, 0.8), bold, right, 276 - m)
	if not read: label(filter_box().position + Vector2(0, 31), "PS1 FILTER: " + ("ON" if g.retro else "OFF"), 23, Color(CREAM, 0.8), bold, right, 276 - m)
	if OS.has_feature("testbuild"): label(filter_box().position + Vector2(0, 79), "%d FPS, QUALITY %d OF 5" % [Engine.get_frames_per_second(), 5 - g.gfx.level], 23, Color(CREAM, 0.8), bold, right, 276 - m)   # only in the phone test app
	if r.on and r.losing() > 0.0 and not g.busted:   # the one warning that needs the middle of the screen
		label(Vector2(0, H * 0.27), "LOSING THEM", 66, CREAM, big, HORIZONTAL_ALIGNMENT_CENTER, W); var bw := 300.0; draw_rect(Rect2((W - bw) / 2, H * 0.27 + 22, bw, 12), INK); draw_rect(Rect2((W - bw) / 2 + 2, H * 0.27 + 24, (bw - 4) * (1.0 - r.losing()), 8), Color("ff6a3c"))
	elif g.msg_t > 0 and not read: label(Vector2(0, H * 0.27), g.msg, 66, Color(CREAM, min(1, g.msg_t)), big, HORIZONTAL_ALIGNMENT_CENTER, W)
	if g.time < 10 and not g.demo and not g.thumb.held() and not Settings.buttons:
		var c := Color(CREAM, clampf(10 - g.time, 0, 0.95)); var lines := ["Drag your thumb to steer", "Pull down to brake", "Pull down while turning to slide"]
		if not OS.has_feature("mobile"): lines = ["Arrows steer, down brakes, space slides", "Or hold the mouse button and drag like a thumb:", "sideways steers, down brakes, down while turning slides"]
		for k in 3: label(Vector2(0, H - 150 + k * 42), lines[k], 31, c, bold, HORIZONTAL_ALIGNMENT_CENTER, W)
