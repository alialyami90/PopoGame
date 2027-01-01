extends Control
## Minimal heads-up display: two bars like a 1970s dash, distance, speed.
var g; var big: Font = load("res://fonts/BarlowCondensed-SemiBoldItalic.ttf"); var bold: Font = load("res://fonts/BarlowCondensed-Bold.ttf")
const CREAM := Color(0.95, 0.91, 0.80); const INK := Color(0.08, 0.07, 0.06, 0.55)
func _process(_d): queue_redraw()
func label(p: Vector2, t: String, size: int, c := CREAM, f: Font = null, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	f = f if f else bold; draw_string(f, p + Vector2(1.5, 2), t, al, w, size, Color(0, 0, 0, 0.5)); draw_string(f, p, t, al, w, size, c)
func meter(p: Vector2, w: float, t: String, f: float, c: Color):
	label(p + Vector2(0, -7), t, 21); draw_rect(Rect2(p, Vector2(w, 11)), INK); draw_rect(Rect2(p + Vector2(2, 2), Vector2((w - 4) * clampf(f, 0, 1), 7)), c)
func _draw():
	if g == null or g.clean: return
	var W := size.x; var H := size.y; var m: float = max(30.0, W * 0.035)
	meter(Vector2(m, 52), 250, "SUSPECT CAR", 1.0 - g.damage, Color(0.80, 0.36, 0.16))
	if not g.busted: label(Vector2(m, 90), ("%d m ahead" % int(g.sus.s - g.me.s - 5)) if g.sus.s - g.me.s > 9 else "right on them" if g.sus.s > g.me.s - 9 else "behind you", 24, CREAM, big)
	var sp := "%d" % int(g.me.v * 2.237); label(Vector2(W - m - 210, H - 34), sp, 74, CREAM, big, HORIZONTAL_ALIGNMENT_RIGHT, 160); label(Vector2(W - m - 42, H - 36), "MPH", 23)
	label(Vector2(W - m - 260, 46), "LOOK: " + g.LOOKS[g.look].name, 21, CREAM, bold, HORIZONTAL_ALIGNMENT_RIGHT, 260)
	label(Vector2(W - m - 260, 84), "PS1 FILTER: " + ("ON" if g.retro else "OFF"), 21, Color(CREAM, 0.75), bold, HORIZONTAL_ALIGNMENT_RIGHT, 260)
	if g.msg_t > 0: label(Vector2(0, H * 0.30), g.msg, 62, Color(CREAM, min(1, g.msg_t)), big, HORIZONTAL_ALIGNMENT_CENTER, W)
	if g.time < 9 and not g.demo: label(Vector2(0, H - 40), "Steer: arrows or A/D, or drag a thumb on the left    Brake: down    Slide: space    Look: L    PS1 filter: P", 23, Color(CREAM, clampf(9 - g.time, 0, 0.9)), bold, HORIZONTAL_ALIGNMENT_CENTER, W)
	if g.touched:
		var c := Vector2(W - m - 70, H - 175); draw_circle(c, 52, INK); draw_arc(c, 52, 0, TAU, 40, Color(CREAM, 0.6), 2.5, true); label(c + Vector2(-50, 8), "BRAKE", 24, CREAM, bold, HORIZONTAL_ALIGNMENT_CENTER, 100)
		if g.steer_id >= 0: draw_circle(g.steer_from, 46, Color(INK, 0.35)); draw_circle(g.steer_from + Vector2(clampf(g.steer_now.x - g.steer_from.x, -70, 70), 0), 26, Color(CREAM, 0.55))
