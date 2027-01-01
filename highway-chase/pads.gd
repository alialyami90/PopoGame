class_name Pads extends Control
## The second way to steer by touch: left and right side by side under the left thumb, slide under the right one.
## They fill the bottom quarter of the screen, below the power-ups. Chosen in the settings; thumb.gd passes the touches on.
## The areas that react are larger than the drawn buttons, and a thumb can roll from one to the next without lifting.
const TOP := 0.76          # where the buttons' area starts, as a share of the height. The power-ups end at 0.75
const TALL := 190.0; const WIDE := 190.0; const SIDE := 20.0; const GAP := 12.0
const CREAM := Thumb.CREAM; const INK := Color(0.08, 0.07, 0.06, 0.45); const AMBER := Color(0.93, 0.62, 0.20, 0.85)
var g; var on := {}        # finger -> button it is on, in the order they came down or moved over
var font: Font = load("res://fonts/BarlowCondensed-Bold.ttf")

func _ready(): set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
func low() -> float:  # clear of the phone's own gesture bar
	var b := 48.0
	if OS.has_feature("mobile"): b = maxf(b, (get_window().size.y - DisplayServer.get_display_safe_area().end.y) * size.y / maxf(1, get_window().size.y) + 24)
	return minf(b, size.y * (1.0 - TOP) - TALL)   # never up out of their own area, whatever the phone reports
func box(id: String) -> Rect2: return Rect2({left = SIDE, right = SIDE + WIDE + GAP, slide = size.x - SIDE - WIDE}[id], size.y - low() - TALL, WIDE, TALL)
func at(p: Vector2) -> String:
	if p.y < size.y * TOP: return ""
	if p.x > (box("right").end.x + box("slide").position.x) / 2: return "slide"
	return "left" if p.x < box("right").position.x - GAP / 2 else "right"

func press(e: InputEventScreenTouch):
	on.erase(e.index); var id := at(e.position)
	if e.pressed and id != "": on[e.index] = id
func drag(e: InputEventScreenDrag):
	if not on.has(e.index): return
	var id := at(e.position)   # a thumb that strays above the buttons keeps the one it was on
	if id != "" and id != on[e.index]: on.erase(e.index); on[e.index] = id
func way() -> float:  # the newest finger decides, so the other direction answers before the first is let go
	var w := 0.0
	for id in on.values(): if id != "slide": w = -1.0 if id == "left" else 1.0
	return w
func sliding() -> bool: return on.values().has("slide")

func _process(_dt: float): visible = Settings.buttons and g != null and not g.clean and not g.demo; queue_redraw()
func _draw():
	var w := way()
	for id in ["left", "right", "slide"]:
		var r := box(id); var down: bool = sliding() if id == "slide" else w == (-1.0 if id == "left" else 1.0); var c := r.get_center()
		if down: r = r.grow(-4)
		Signs.plate(self, r, AMBER if down else INK, 34); Signs.ring(self, r.grow(-3), Color(INK if down else CREAM, 0.75), 31, 3.5)
		var ink := Color(0.10, 0.08, 0.06) if down else Color(CREAM, 0.92)
		if id == "slide":   # two bent tyre marks over the word
			for k in 2: draw_arc(c + Vector2(-52 + k * 30, 42), 78, -1.35, -0.25, 20, ink, 9.0, true)
			draw_string(font, Vector2(r.position.x, r.end.y - 22), "SLIDE", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 38, ink)
		else: var d := -1.0 if id == "left" else 1.0; draw_polyline(PackedVector2Array([c + Vector2(-20 * d, -42), c + Vector2(22 * d, 0), c + Vector2(-20 * d, 42)]), ink, 15.0, true)
