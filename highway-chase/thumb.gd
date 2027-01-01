class_name Thumb extends Control
## One-thumb driving. Press anywhere and a stick appears under the thumb: drag sideways to steer,
## pull down to brake, pull down while turning to slide. The car accelerates by itself.
## With Settings.buttons on, the touches go to the buttons in pads.gd instead.
const REACH := 105.0       # sideways drag for full lock, on a screen 720 wide (about 1 cm on a phone)
const PULL := 75.0         # downward pull that starts braking
const LET_GO := 45.0       # and the point where it stops, lower so it never flickers
const SLIDE_AT := 0.55     # share of full lock that turns a brake into a slide
const CREAM := Color(0.95, 0.91, 0.80); const INK := Color(0.08, 0.07, 0.06, 0.55)
var id := -1; var home := Vector2.ZERO; var now := Vector2.ZERO
var pads := Pads.new(); var steer := 0.0; var brake := false; var slide := false
var font: Font = load("res://fonts/BarlowCondensed-Bold.ttf")

func _ready(): add_child(pads); set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
func _notification(what: int): if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: release()
func held() -> bool: return id >= 0 or pads.way() != 0.0
func pace() -> float: return 9.0 if id >= 0 else Steering.KEY_PACE   # how fast the wheel follows
func release(): pads.on.clear(); id = -1; steer = 0.0; brake = false; slide = false

func _pads(): steer = pads.way() * (1.0 if Settings.assisted else Steering.KEYS); slide = pads.sliding(); brake = false
func press(e: InputEventScreenTouch):
	if Settings.buttons: pads.press(e); _pads(); return
	if e.pressed and id < 0: id = e.index; home = e.position; now = e.position
	elif not e.pressed and e.index == id: release()
func drag(e: InputEventScreenDrag):
	if Settings.buttons: pads.drag(e); _pads(); return
	if e.index != id: return
	now = e.position
	home.x = clampf(home.x, now.x - REACH, now.x + REACH)           # the stick follows a long drag, so turning back is instant
	home.y = clampf(home.y, now.y - PULL * 1.6, now.y)
	var x := (now.x - home.x) / REACH; var pull := now.y - home.y
	steer = signf(x) * pow(clampf((absf(x) - 0.06) / 0.94, 0, 1), 1.35)   # gentle near the middle, for small corrections
	if pull < LET_GO: brake = false; slide = false
	elif pull > PULL and not slide: slide = absf(x) > SLIDE_AT; brake = not slide   # a slide lasts until the thumb comes back up, so you can countersteer

func _process(dt: float):
	if id >= 0 and not brake and not slide: home.y = lerpf(home.y, now.y, 1 - exp(-1.5 * dt))  # a thumb sweeps in an arc; forget slow drift
	queue_redraw()
func _draw():
	if id < 0: return
	var on := brake or slide
	draw_circle(home, 62, Color(INK, 0.28)); draw_arc(home, 62, 0, TAU, 48, Color(CREAM, 0.35), 2.0, true)
	for s in [-1.0, 1.0]: _arrow(home + Vector2(s * 84, 0), Vector2(s, 0), Color(CREAM, 0.25 + 0.7 * maxf(0, steer * s)))
	_arrow(home + Vector2(0, 84), Vector2.DOWN, Color(1.0, 0.45, 0.25, 0.95) if on else Color(CREAM, 0.3))
	draw_circle(now, 34, Color(0.80, 0.36, 0.16, 0.7) if on else Color(CREAM, 0.5))
	if on:   # above the thumb, where the hand doesn't hide it
		var p := home + Vector2(-100, -84)
		draw_string(font, p + Vector2(1.5, 2), "SLIDE" if slide else "BRAKE", HORIZONTAL_ALIGNMENT_CENTER, 200, 34, Color(0, 0, 0, 0.5)); draw_string(font, p, "SLIDE" if slide else "BRAKE", HORIZONTAL_ALIGNMENT_CENTER, 200, 34, CREAM)
func _arrow(p: Vector2, d: Vector2, c: Color): var n := d.orthogonal() * 11; draw_polyline(PackedVector2Array([p - n - d * 5, p + d * 6, p + n - d * 5]), c, 4.0, true)
