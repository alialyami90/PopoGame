class_name Report extends Control
## The police report that opens a chase: stars, what the suspect did, and the car to look for.
## A green board that drops in from the top of the screen while the police car pulls out, and lifts away once it has been read.

const STAY := 6.4; const IN := 0.32; const OUT := 0.30     # seconds: on screen, dropping in, lifting away
const STAR_AT := 0.34; const STAR_GAP := 0.11              # when the first star lands, and the time between them
var g; var t := -1.0; var tall := 300.0

func setup(game): g = game; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; visible = false
func open(): t = 0.0; visible = true; if g.power.shots.has("radio"): g.power.shots.radio.play()
func close(): t = maxf(t, STAY - OUT)
func showing() -> bool: return t >= 0.0 and t < STAY - OUT       # the meters wait until the board lifts
func _process(dt: float):
	if t < 0.0: return
	t += dt; queue_redraw()
	if t >= STAY: t = -1.0; visible = false

static func star(ci: CanvasItem, p: Vector2, r: float, c: Color, on := true):
	var s := PackedVector2Array()
	for k in 10: s.append(p + Vector2.UP.rotated(k * PI / 5) * r * (1.0 if k % 2 == 0 else 0.46))
	if on: ci.draw_colored_polygon(s, c)
	s.append(s[0]); ci.draw_polyline(s, c, r * 0.11, true)

func _draw():
	if g == null or t < 0.0: return
	var u := minf(size.x / 720.0, size.y / 1180.0); var x := 24.0 * u; var w: float = g.hud.pause_box().position.x - x - 8 * u   # the pause button keeps its corner
	var m := 30.0 * u; var z := 36.0 * u; var font: Font = Signs.sign_font; var what: String = g.wanted.text
	var box := font.get_multiline_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, w - m * 2, int(z)); tall = 104 * u + box.y + 74 * u
	var drop := 1.0 - pow(1.0 - clampf(t / IN, 0, 1), 4); var lift := pow(clampf((t - STAY + OUT) / OUT, 0, 1), 3)
	var y: float = g.hud.top() - (tall + g.hud.top() + 40 * u) * (1.0 - drop + lift)
	Signs.board(self, Rect2(x, y, w, tall), Signs.GREEN, Signs.CREAM, u)
	for k in 6:
		var p := Vector2(x + m + 27 * u + k * 62 * u, y + 62 * u); star(self, p, 25 * u, Color(Signs.CREAM, 0.34), false)
		var s := clampf((t - STAR_AT - k * STAR_GAP) / 0.20, 0, 1)
		if k < g.wanted.stars and s > 0: star(self, p, 25 * u * (1.0 + 0.9 * pow(1.0 - s, 3)), Color(Signs.YELLOW, minf(1, s * 2)))
	draw_multiline_string(font, Vector2(x + m, y + 104 * u + font.get_ascent(int(z))), what, HORIZONTAL_ALIGNMENT_LEFT, w - m * 2, int(z), -1, Signs.CREAM)
	Signs.text(self, Vector2(x + m, y + tall - 30 * u), "%s, %d miles to the state line" % [g.wanted.name, roundi(g.wanted.border / Rules.MILE)], Signs.fit("%s, %d miles to the state line" % [g.wanted.name, 9], 28 * u, w - m * 2, Signs.text_font), Color(Signs.CREAM, 0.88), Signs.text_font)
